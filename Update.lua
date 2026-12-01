-- Tells you once per session when someone in your guild or group runs a newer LevelSmith. Add-ons cannot download or install
-- anything, so it only says where to get it: the CurseForge app on a PC, DS Forever's Settings > Add-ons on the AYN Thor.
-- How: each copy says its version on the hidden add-on channel ("V:0.9.4") at login and when your group changes, and answers a
-- copy older than itself, so a newer version spreads to the people who need to hear about it. Nothing personal is sent.
local _, LS = ...
local PREFIX = "LevelSmith"
local CI = C_ChatInfo
local CHANNELS = { GUILD = true, PARTY = true, RAID = true }

-- "0.9.4" (or "v0.9.4") -> a comparable number; anything else -> nil (a development copy never claims to be newer)
local function Parse(v)
  if type(v) ~= "string" then return nil end
  local a, b, c = v:match("^v?(%d+)%.(%d+)%.(%d+)$")
  if not a then return nil end
  return tonumber(a) * 1000000 + tonumber(b) * 1000 + tonumber(c)
end
LS.ParseVersion = Parse
function LS.NewerVersion(theirs, mine)
  local t, m = Parse(theirs), Parse(mine)
  return t ~= nil and m ~= nil and t > m
end

local told = false
local lastSent = {}
local function Send(channel)
  if not (CI and type(CI.SendAddonMessage) == "function") or not Parse(LS.version) then return end
  local now = GetTime and GetTime() or 0
  if lastSent[channel] and now - lastSent[channel] < 60 then return end
  lastSent[channel] = now
  pcall(CI.SendAddonMessage, PREFIX, "V:" .. LS.version, channel)
end

function LS.AnnounceVersion()
  if IsInGuild and IsInGuild() then Send("GUILD") end
  if IsInRaid and IsInRaid() then Send("RAID") elseif IsInGroup and IsInGroup() then Send("PARTY") end
end

function LS.OnVersionMessage(prefix, text, channel)
  pcall(function()
    if prefix ~= PREFIX or type(text) ~= "string" then return end
    local v = text:match("^V:(%S+)$")
    if not Parse(v) then return end
    if LS.NewerVersion(v, LS.version) then
      LS.newerSeen = v
      if not told then
        told = true
        LS.Say("version " .. v .. " is out (you have " .. tostring(LS.version) .. "). Update it in the CurseForge app, or on the AYN Thor in"
          .. " DS Forever's Settings > Add-ons.")
      end
    elseif LS.NewerVersion(LS.version, v) and CHANNELS[channel] then
      Send(channel)                                  -- they are behind: tell them (at most once a minute per channel)
    end
  end)
end

if CI and type(CI.RegisterAddonMessagePrefix) == "function" then pcall(CI.RegisterAddonMessagePrefix, PREFIX) end
local ev = CreateFrame("Frame")
for _, e in ipairs({ "CHAT_MSG_ADDON", "PLAYER_ENTERING_WORLD", "GROUP_ROSTER_UPDATE" }) do pcall(ev.RegisterEvent, ev, e) end
ev:SetScript("OnEvent", function(_, event, ...)
  if event == "CHAT_MSG_ADDON" then
    LS.OnVersionMessage(...)
  elseif event == "PLAYER_ENTERING_WORLD" then
    if C_Timer and C_Timer.After then C_Timer.After(15, LS.AnnounceVersion) end
  else
    LS.AnnounceVersion()
  end
end)
