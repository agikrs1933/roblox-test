-- Tes simulasi session lock DataStore Patch 0.0.16 (Lune).
-- Jalankan: ~/workspace/tools/lune/lune run tests/session_lock_test.luau
--
-- Fungsi transform di bawah MENIRU persis logika di
-- src/MainServer.server.lua (lockIsActive/makeLock ~1405-1441,
-- releaseSessionLock 1443, refreshSessionLock 1486, loadData 1552,
-- saveData 1641) dengan os.time()/task.wait() diganti jam palsu dan
-- DataStore diganti mock. DataStore asli Roblox TIDAK diuji di sini.
-- Bila logika lock di MainServer berubah, tes ini harus diperbarui.

local TTL = 120
local passed, failed = 0, 0

local function check(name, condition)
	if condition then
		passed += 1
		print("PASS " .. name)
	else
		failed += 1
		print("FAIL " .. name)
	end
end

local function deepCopy(value)
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for k, v in pairs(value) do
		copy[k] = deepCopy(v)
	end
	return copy
end

local function shallowCopy(source)
	local copy = {}
	for k, v in pairs(source) do
		copy[k] = v
	end
	return copy
end

-- Mock DataStore: UpdateAsync(key, transform); transform mengembalikan
-- nil = penulisan dibatalkan (semantik Roblox). Kegagalan bisa
-- disuntikkan sebelum commit (failNext) atau sesudah commit
-- (commitThenFailNext, meniru error jaringan setelah server menulis).
local function newMockStore()
	local store = {
		data = {},
		failNext = 0,
		commitThenFailNext = 0,
		updateCalls = 0,
		onUpdate = nil, -- hook reentransi untuk tes save terserialisasi
	}
	function store:UpdateAsync(key, transform)
		self.updateCalls += 1
		if self.onUpdate then
			local hook = self.onUpdate
			self.onUpdate = nil
			hook()
		end
		if self.failNext > 0 then
			self.failNext -= 1
			error("simulated DataStore error (pre-commit)")
		end
		local old = deepCopy(self.data[key])
		local newValue = transform(old)
		if newValue == nil then
			return old -- dibatalkan, tidak ada penulisan
		end
		self.data[key] = deepCopy(newValue)
		if self.commitThenFailNext > 0 then
			self.commitThenFailNext -= 1
			error("simulated DataStore error (post-commit)")
		end
		return deepCopy(newValue)
	end
	return store
end

-- ===== Transform murni (cermin MainServer) =====

local function lockIsActive(lock, now)
	return type(lock) == "table"
		and type(lock.sessionId) == "string"
		and type(lock.expiresAt) == "number"
		and lock.expiresAt > now
end

local function makeLock(sessionId, now)
	return { sessionId = sessionId, jobId = "job-test", expiresAt = now + TTL }
end

-- loadData: acquire + snapshot. Mengembalikan outcome, rawSnapshot.
local function acquireOnce(store, key, sessionId, now)
	local outcome, snapshot = nil, nil
	local ok = pcall(function()
		store:UpdateAsync(key, function(old)
			if old ~= nil and type(old) ~= "table" then
				outcome = "corrupt"
				return nil
			end
			local lock = old and old._SessionLock
			if lockIsActive(lock, now) and lock.sessionId ~= sessionId then
				outcome = "locked"
				return nil
			end
			outcome = "acquired"
			snapshot = old
			local copy = old and shallowCopy(old) or {}
			copy._SessionLock = makeLock(sessionId, now)
			return copy
		end)
	end)
	if not ok then
		return "error", nil
	end
	return outcome, snapshot
end

-- loadData penuh: retry error 3x (backoff 1,2), retry locked 5x
-- percobaan (tunggu 3 dtk), selain itu sesi tidak disimpan.
-- waitFn(seconds) memajukan jam palsu.
local function loadSim(store, key, sessionId, clock, waitFn)
	local errorRetries, lockedRetries = 0, 0
	while true do
		local outcome, snapshot = acquireOnce(store, key, sessionId, clock.now)
		if outcome == "acquired" then
			return "ok", snapshot
		elseif outcome == "corrupt" then
			return "failed", nil
		elseif outcome == "locked" then
			lockedRetries += 1
			if lockedRetries > 4 then
				return "locked", nil
			end
			waitFn(3)
		else -- error
			errorRetries += 1
			if errorRetries >= 3 then
				-- MainServer: task.spawn(releaseSessionLock) untuk
				-- membersihkan lock yang mungkin ter-commit.
				releaseSim(store, key, sessionId)
				return "failed", nil
			end
			waitFn(errorRetries)
		end
	end
end

-- refreshSessionLock: "ok" | "lost" | "error"
local function refreshSim(store, key, sessionId, now)
	local outcome = nil
	local ok = pcall(function()
		store:UpdateAsync(key, function(old)
			if type(old) == "table"
				and type(old._SessionLock) == "table"
				and old._SessionLock.sessionId == sessionId then
				outcome = "ok"
				local copy = shallowCopy(old)
				copy._SessionLock = makeLock(sessionId, now)
				return copy
			end
			outcome = "lost"
			return nil
		end)
	end)
	if not ok then
		return "error"
	end
	return outcome or "error"
end

-- Satu percobaan save (transform saveData): "saved" | "lost" | "error"
local function saveOnce(store, key, sessionId, payload, now)
	local outcome = nil
	local ok = pcall(function()
		store:UpdateAsync(key, function(old)
			if old == nil then
				outcome = "saved"
				local copy = shallowCopy(payload)
				copy._SessionLock = makeLock(sessionId, now)
				return copy
			end
			if type(old) == "table"
				and type(old._SessionLock) == "table"
				and old._SessionLock.sessionId == sessionId then
				outcome = "saved"
				local copy = shallowCopy(payload)
				copy._SessionLock = makeLock(sessionId, now)
				return copy
			end
			outcome = "lost"
			return nil
		end)
	end)
	if not ok then
		return "error"
	end
	return outcome
end

-- saveData penuh: retry error 3x backoff 1,2; lost tidak di-retry.
local function saveSim(store, key, sessionId, payload, clock, waitFn)
	for attempt = 1, 3 do
		local outcome = saveOnce(store, key, sessionId, payload, clock.now)
		if outcome == "saved" then
			return "saved"
		elseif outcome == "lost" then
			return "lost"
		end
		if attempt < 3 then
			waitFn(attempt)
		end
	end
	return "error"
end

-- releaseSessionLock (tanpa menunggu save berjalan): hanya melepas
-- lock milik sessionId ini, retry 2x.
function releaseSim(store, key, sessionId)
	for _ = 1, 2 do
		local ok = pcall(function()
			store:UpdateAsync(key, function(old)
				if type(old) == "table"
					and type(old._SessionLock) == "table"
					and old._SessionLock.sessionId == sessionId then
					local copy = shallowCopy(old)
					copy._SessionLock = nil
					return copy
				end
				return nil
			end)
		end)
		if ok then
			return true
		end
	end
	return false
end

local function newClock(start)
	local clock = { now = start }
	local function waitFn(seconds)
		clock.now += seconds
	end
	return clock, waitFn
end

-- ===== 1. Konflik dua sesi =====
do
	local store = newMockStore()
	local clock, waitFn = newClock(1000)
	store.data.player_1 = { Gold = 500 }
	local statusA, snapA = loadSim(store, "player_1", "sesi-A", clock, waitFn)
	check("1a sesi A acquire ok", statusA == "ok" and snapA.Gold == 500)
	check("1b lock A tertulis TTL 120",
		store.data.player_1._SessionLock.sessionId == "sesi-A"
			and store.data.player_1._SessionLock.expiresAt == 1120)

	local statusB = loadSim(store, "player_1", "sesi-B", clock, waitFn)
	check("1c sesi B ditolak (locked) setelah retry", statusB == "locked")
	check("1d data+lock A tidak ditimpa B",
		store.data.player_1.Gold == 500
			and store.data.player_1._SessionLock.sessionId == "sesi-A")
	-- B dalam mode tidak disimpan; kalaupun save dipanggil paksa,
	-- transform harus menolak menimpa.
	local forced = saveSim(store, "player_1", "sesi-B", { Gold = 0 }, clock, waitFn)
	check("1e save paksa sesi B ditolak (lost)", forced == "lost"
		and store.data.player_1.Gold == 500)
	local savedA = saveSim(store, "player_1", "sesi-A", { Gold = 700 }, clock, waitFn)
	check("1f save sesi A ok + lock diperpanjang",
		savedA == "saved" and store.data.player_1.Gold == 700
			and store.data.player_1._SessionLock.expiresAt == clock.now + TTL)
end

-- ===== 2. Load gagal =====
do
	local store = newMockStore()
	local clock, waitFn = newClock(2000)
	store.data.player_2 = { Gold = 999 }
	store.failNext = 3
	local status = loadSim(store, "player_2", "sesi-A", clock, waitFn)
	check("2a load error 3x -> failed (sesi tidak disimpan)", status == "failed")
	check("2b data lama utuh, tidak ada lock tertulis",
		store.data.player_2.Gold == 999
			and store.data.player_2._SessionLock == nil)

	store.failNext = 2 -- gagal 2x, percobaan ke-3 berhasil
	local status2, snap2 = loadSim(store, "player_2", "sesi-A", clock, waitFn)
	check("2c load retry lalu berhasil", status2 == "ok" and snap2.Gold == 999)

	-- Error sesudah commit: lock A tertulis walau client melihat
	-- error; retry dengan sessionId sama harus tetap acquire.
	local store2 = newMockStore()
	local clock2, waitFn2 = newClock(3000)
	store2.data.player_3 = { Gold = 42 }
	store2.commitThenFailNext = 1
	local status3, snap3 = loadSim(store2, "player_3", "sesi-A", clock2, waitFn2)
	check("2d commit-then-error lalu retry sessionId sama -> ok",
		status3 == "ok" and snap3.Gold == 42
			and store2.data.player_3._SessionLock.sessionId == "sesi-A")

	-- Data korup: tidak ditimpa.
	local store3 = newMockStore()
	local clock3, waitFn3 = newClock(4000)
	store3.data.player_4 = "korup"
	local status4 = loadSim(store3, "player_4", "sesi-A", clock3, waitFn3)
	check("2e data korup -> failed, tidak ditimpa",
		status4 == "failed" and store3.data.player_4 == "korup")
end

-- ===== 3. Save gagal + retry =====
do
	local store = newMockStore()
	local clock, waitFn = newClock(5000)
	loadSim(store, "player_5", "sesi-A", clock, waitFn)
	saveSim(store, "player_5", "sesi-A", { Gold = 100 }, clock, waitFn)

	store.failNext = 2
	local r1 = saveSim(store, "player_5", "sesi-A", { Gold = 200 }, clock, waitFn)
	check("3a save gagal 2x lalu retry berhasil",
		r1 == "saved" and store.data.player_5.Gold == 200)

	store.failNext = 3
	local r2 = saveSim(store, "player_5", "sesi-A", { Gold = 300 }, clock, waitFn)
	check("3b save gagal 3x -> error, data lama + lock A utuh",
		r2 == "error" and store.data.player_5.Gold == 200
			and store.data.player_5._SessionLock.sessionId == "sesi-A")
	-- Save berikutnya (autosave) masih bisa menyelamatkan progres.
	local r3 = saveSim(store, "player_5", "sesi-A", { Gold = 300 }, clock, waitFn)
	check("3c save berikutnya berhasil", r3 == "saved"
		and store.data.player_5.Gold == 300)
end

-- ===== 4. Lock kedaluwarsa diambil alih (server crash) =====
do
	local store = newMockStore()
	local clock, waitFn = newClock(6000)
	loadSim(store, "player_6", "sesi-A", clock, waitFn)
	saveSim(store, "player_6", "sesi-A", { Gold = 1234 }, clock, waitFn)
	-- A crash: tidak ada refresh/release. Majukan melewati TTL.
	clock.now += TTL + 1
	local statusB, snapB = loadSim(store, "player_6", "sesi-B", clock, waitFn)
	check("4a lock kedaluwarsa diambil alih B, data A termuat",
		statusB == "ok" and snapB.Gold == 1234
			and store.data.player_6._SessionLock.sessionId == "sesi-B")
	check("4b refresh sesi lama A ditolak (lost)",
		refreshSim(store, "player_6", "sesi-A", clock.now) == "lost")
	local rA = saveSim(store, "player_6", "sesi-A", { Gold = 0 }, clock, waitFn)
	check("4c save sesi lama A ditolak, data B aman",
		rA == "lost" and store.data.player_6.Gold == 1234)
	releaseSim(store, "player_6", "sesi-A")
	check("4d release sesi lama tidak melepas lock B",
		store.data.player_6._SessionLock.sessionId == "sesi-B")
end

-- ===== 5. Refresh: pemilik ok, sesi lain ditolak =====
do
	local store = newMockStore()
	local clock, waitFn = newClock(7000)
	loadSim(store, "player_7", "sesi-A", clock, waitFn)
	local expiry0 = store.data.player_7._SessionLock.expiresAt
	clock.now += 60 -- jadwal refresh
	check("5a refresh sesi lain ditolak, expiry tidak berubah",
		refreshSim(store, "player_7", "sesi-B", clock.now) == "lost"
			and store.data.player_7._SessionLock.expiresAt == expiry0)
	check("5b refresh pemilik memperpanjang TTL",
		refreshSim(store, "player_7", "sesi-A", clock.now) == "ok"
			and store.data.player_7._SessionLock.expiresAt == clock.now + TTL)
	store.failNext = 1
	check("5c refresh error dilaporkan sebagai error (di-retry loop)",
		refreshSim(store, "player_7", "sesi-A", clock.now) == "error")
end

-- ===== 6. Release normal =====
do
	local store = newMockStore()
	local clock, waitFn = newClock(8000)
	loadSim(store, "player_8", "sesi-A", clock, waitFn)
	saveSim(store, "player_8", "sesi-A", { Gold = 555 }, clock, waitFn)
	releaseSim(store, "player_8", "sesi-A")
	check("6a release menghapus lock, data utuh",
		store.data.player_8._SessionLock == nil
			and store.data.player_8.Gold == 555)
	local statusB, snapB = loadSim(store, "player_8", "sesi-B", clock, waitFn)
	check("6b sesi B langsung acquire setelah release",
		statusB == "ok" and snapB.Gold == 555)
end

-- ===== 7. Save saat lock hilang / record kosong =====
do
	local store = newMockStore()
	local clock, waitFn = newClock(9000)
	store.data.player_9 = { Gold = 77 } -- record lama tanpa lock
	local r = saveSim(store, "player_9", "sesi-A", { Gold = 0 }, clock, waitFn)
	check("7a save tanpa lock di record -> lost, tidak menimpa",
		r == "lost" and store.data.player_9.Gold == 77)
	local r2 = saveSim(store, "player_baru", "sesi-A", { Gold = 10 }, clock, waitFn)
	check("7b save record kosong -> saved + klaim lock",
		r2 == "saved" and store.data.player_baru.Gold == 10
			and store.data.player_baru._SessionLock.sessionId == "sesi-A")
end

-- ===== 8. Save terserialisasi: perubahan saat save berjalan =====
-- Meniru loop saveData: save kedua saat save pertama berjalan hanya
-- menandai dirty; loop mengulang dengan snapshot terbaru.
do
	local store = newMockStore()
	local clock, waitFn = newClock(10000)
	loadSim(store, "player_10", "sesi-A", clock, waitFn)
	local data = { Gold = 100 }
	local saving, dirty = false, false
	local function saveSerialized()
		if saving then
			dirty = true
			return
		end
		saving = true
		repeat
			dirty = false
			saveSim(store, "player_10", "sesi-A",
				{ Gold = data.Gold }, clock, waitFn)
		until not dirty
		saving = false
	end
	-- Saat UpdateAsync pertama berjalan, Gold berubah + save diminta lagi.
	store.onUpdate = function()
		data.Gold = 250
		saveSerialized()
	end
	local callsBefore = store.updateCalls
	saveSerialized()
	check("8a snapshot terbaru tersimpan, bukan snapshot lama",
		store.data.player_10.Gold == 250)
	check("8b tepat 2 UpdateAsync (awal + dirty), tidak saling menimpa",
		store.updateCalls - callsBefore == 2)
end

print(string.format("\n%d passed, %d failed", passed, failed))
if failed > 0 then
	error("session_lock_test: " .. failed .. " tes gagal")
end
