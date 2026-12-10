local mq = require("mq")
local logger = require("bazutils.lib.lwlogger")

local BazaarUtility = require("bazutils.BazaarUtility")
local Binds = require("bazutils.binds")
local tlo = require("bazutils.tlo")

logger.SetAppName("BazUtils")
logger.SetLevel("INFO")
logger.SetColors("AppName", "ModuleName", "Level", "Time", "Character", "Source", "MulticoloredVariables")
logger.SetIncludeTime("milliseconds")
logger.SetIncludeCharacter("Server.Character.Zone")
logger.SetIncludeSource("full")
logger.SetOutputFile(true)

local TICK_MS = 300
local SCHEDULE_CHECK_S = 60 -- how often (seconds) we check for due queries

local bazaar = BazaarUtility.new()
tlo.register(bazaar)
Binds.setup(bazaar)

local function main()
	logger.Info("Loaded — /bzz --help for commands")

	local lastCheck = 0

	while mq.TLO.EverQuest.GameState() == "INGAME" do
		mq.doevents()
		bazaar:drainQueue()

		-- Periodically fire any saved auto-buy queries whose timer expired
		local now = os.time()
		if now - lastCheck >= SCHEDULE_CHECK_S then
			lastCheck = now
			bazaar:runDueQueries()
		end

		mq.delay(TICK_MS)
	end

	Binds.teardown()
	tlo.unregister()
end

main()

