-- Modules/Market/Deals.lua: builds the list of AH items that some
-- profession can salvage (disenchant today), with their salvage value.
-- The work is spread over frames (a few ms each) so a big AH never stalls
-- the game, and the result is cached per MarketData version (a new scan,
-- merge, market switch or learned disenchant starts a new build).
--
-- A row: { id, buyout, qty, auctions, age, time, source, srcName,
--          value, complete, parts, kind, short, name, link, quality, ilvl, icon }
-- Profit and colors are worked out at display time (Calc.Apply), because
-- they depend on settings (AH cut on or off).
local _, NP = ...
local MD = NP.MarketData
local Deals = { rows = {}, version = nil, state = "idle", waiting = {} }
NP.MarketDeals = Deals

Deals.BUDGET_MS = 4
Deals.RETRY_DELAY = 2   -- seconds before items still loading are asked again
Deals.MAX_RETRIES = 3

local function maxAge()
  local p = NP.db and NP.db.profile and NP.db.profile.market
  return ((p and p.maxAgeHours) or 24) * 3600
end

local function itemInfo(row)
  local name, link, quality, ilvl, _, _, _, _, _, icon = NP.GetItemInfo(row.id)
  if not name then return false end
  row.name, row.link, row.quality, row.ilvl, row.icon = name, link, quality, ilvl, icon
  return true
end

-- One item: a row, or nil. pending = true when it should be asked again.
local function evaluate(id, now, sources, ageLimit)
  local l = MD:Listing(id, now)
  if not l or l.age > ageLimit then return nil end
  local anyPending = false
  for _, src in ipairs(sources) do
    local value, complete, parts, pending = MD:SalvageValue(src.kind, id)
    if value then
      l.value, l.complete, l.parts = value, complete, parts
      l.kind, l.short, l.label = src.kind, src.short, src.label
      if not itemInfo(l) then
        l.name = "item:" .. id
        l.pendingInfo = true
      end
      return l
    elseif pending then
      anyPending = true
    end
  end
  return nil, anyPending
end

local function request(id)
  if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
end

-- Runs a job until done or out of time. Returns true when done.
function Deals:Step(job, budgetMs)
  local stopAt = budgetMs and (debugprofilestop() + budgetMs) or nil
  while job.i < #job.ids do
    job.i = job.i + 1
    local id = job.ids[job.i]
    local row, pending = evaluate(id, job.now, job.sources, job.ageLimit)
    if row then
      job.rows[#job.rows + 1] = row
      if row.pendingInfo then job.pending[#job.pending + 1] = id; request(id) end
    elseif pending then
      job.pending[#job.pending + 1] = id
      request(id)
    end
    if stopAt and debugprofilestop() > stopAt then return false end
  end
  return true
end

local function newJob(ids)
  return {
    ids = ids, i = 0, rows = {}, pending = {}, now = time(),
    sources = NP:SalvageSources(), ageLimit = maxAge(), version = MD:Version(),
  }
end

local function finish(self, job)
  self.job = nil
  self.rows = job.rows
  self.version = job.version
  self.builtAt = job.now
  self.pendingCount = #job.pending
  self.state = "done"
  local waiting = self.waiting
  self.waiting = {}
  for _, fn in ipairs(waiting) do
    local ok, err = pcall(fn, self.rows)
    if not ok then NP.Error("Deals callback", err) end
  end
  -- items whose info was still loading: one more pass for just those
  if #job.pending > 0 and (self.retries or 0) < self.MAX_RETRIES and C_Timer then
    self.retries = (self.retries or 0) + 1
    local ids = job.pending
    C_Timer.After(self.RETRY_DELAY, function()
      if self.job or self.version ~= job.version then return end
      local extra = newJob(ids)
      extra.version = job.version
      self:Step(extra)
      if #extra.rows > 0 then
        local have = {}
        for i, r in ipairs(self.rows) do have[r.id] = i end
        for _, r in ipairs(extra.rows) do
          if have[r.id] then self.rows[have[r.id]] = r else self.rows[#self.rows + 1] = r end
        end
        self.pendingCount = #extra.pending
        if self.onUpdate then pcall(self.onUpdate, self.rows) end
      end
    end)
  end
end

local runner = CreateFrame("Frame")
runner:Hide()
runner:SetScript("OnUpdate", function()
  local job = Deals.job
  if not job then runner:Hide() return end
  local ok, done = pcall(Deals.Step, Deals, job, Deals.BUDGET_MS)
  if not ok then
    NP.Error("Deals build", done)
    Deals.job, Deals.state = nil, "idle"
    runner:Hide()
    return
  end
  if done then
    runner:Hide()
    finish(Deals, job)
  end
end)

-- fn(rows) once a list for the current data is ready (at once when cached).
-- force = rebuild even when the data hasn't changed.
function Deals:Request(fn, force)
  if fn then self.waiting[#self.waiting + 1] = fn end
  local version = MD:Version()
  if not force and self.state == "done" and self.version == version and not self.job then
    local waiting = self.waiting
    self.waiting = {}
    for _, f in ipairs(waiting) do pcall(f, self.rows) end
    return
  end
  if self.job and self.job.version == version and not force then return end -- already on it
  if MD:Status() ~= "ok" then
    self.rows, self.version, self.state = {}, version, "done"
    local waiting = self.waiting
    self.waiting = {}
    for _, f in ipairs(waiting) do pcall(f, self.rows) end
    return
  end
  self.retries = 0
  self.job = newJob(MD:ItemIDs())
  self.state = "building"
  runner:Show()
end

-- The whole build in one go (slash command, tests).
function Deals:BuildNow()
  self.retries = self.MAX_RETRIES -- no delayed retry pass
  local job = newJob(MD:Status() == "ok" and MD:ItemIDs() or {})
  self.job = job
  self:Step(job)
  runner:Hide()
  finish(self, job)
  return self.rows
end

function Deals:Busy() return self.job ~= nil end
function Deals:Progress()
  local job = self.job
  if not job or #job.ids == 0 then return 1 end
  return job.i / #job.ids
end
