-- Core/Log.lua: a session log in NyteProfLogDB, read from the
-- SavedVariables file after a test session (no screenshots or transcribing).
-- Off unless turned on with /prof log (players don't need it).
-- It holds only plain values: strings, numbers, booleans. Chat text is
-- stored only for messages that matched a profession keyword, and only the
-- link part (what's needed to verify link formats), never whole chats.
local _, NP = ...
local Log = {}
NP.Log = Log

local MAX_SESSIONS, MAX_ENTRIES = 6, 500
local session

local function plain(v, depth)
  local t = type(v)
  if v == nil or t == "number" or t == "boolean" then return v end
  if issecretvalue and issecretvalue(v) then return "<secret>" end
  if t == "string" then return v:sub(1, 300) end
  if t == "table" and (depth or 0) < 3 then
    local out = {}
    for k, x in pairs(v) do
      if type(k) == "string" or type(k) == "number" then out[k] = plain(x, (depth or 0) + 1) end
    end
    return out
  end
  return tostring(t)
end

function Log:Start()
  NyteProfLogDB = type(NyteProfLogDB) == "table" and NyteProfLogDB or {}
  local db = NyteProfLogDB
  db.sessions = type(db.sessions) == "table" and db.sessions or {}
  -- testers from before 1.0.0 already have sessions: theirs stays on
  if db.on == nil then db.on = #db.sessions > 0 end
  if not db.on then
    db.sessions, session = {}, nil
    return nil
  end
  session = {
    started = (date and date("%Y-%m-%d %H:%M:%S")) or "?",
    version = NP.VERSION,
    entries = {},
  }
  table.insert(db.sessions, session)
  while #db.sessions > MAX_SESSIONS do table.remove(db.sessions, 1) end
  return session
end

-- kind: short tag ("probe", "chat", "trade", "cast"...); data: a table of plain values
function Log:Add(kind, data)
  if not session then return end
  if #session.entries >= MAX_ENTRIES then
    session.dropped = (session.dropped or 0) + 1
    return
  end
  local e = plain(data or {})
  e.k = kind
  e.t = math.floor(((GetTime and GetTime()) or 0) * 10) / 10
  session.entries[#session.entries + 1] = e
end

function Log:Set(key, value)
  if session then session[key] = plain(value) end
end

function Log:Session() return session end

-- "/prof log": on (from now) or off (and emptied)
function Log:Toggle()
  local db = NyteProfLogDB
  db.on = not db.on
  if db.on then self:Start() else db.sessions, session = {}, nil end
  return db.on
end
