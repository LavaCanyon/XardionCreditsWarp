-- Xardion (USA), BizHawk: READ-ONLY checksum HUD.
-- No memory writes, inputs, state loads, CPU hooks, file writes, or speed changes.
-- Target for the acquisition/credits glitch is $2C.
-- Load the ROM first, then open this file in Tools > Lua Console.

local wram, sram
for _, name in pairs(memory.getmemorydomainlist()) do
  if name == 'WRAM' then wram = name end
  local simple = name:lower():gsub('[^a-z]', '')
  if simple == 'cartram' or simple == 'sram' or simple == 'saveram'
      or simple == 'cartridgeram' then
    sram = name
  end
end
assert(wram, 'No WRAM domain found. Load Xardion with a supported SNES core first.')
local function r(a) return memory.read_u8(a, wram) end
local function hex(v) return string.format('%02X', v) end
local signature = {0xAA,0xBB,0xCC,0xDD,0xEE,0xFF,0,0}
local live = 0
local saved_text = sram and 'SRAM: waiting for a save' or 'SRAM: core domain not found'
local ticks = 0
local previous_mode = -1
local previous_work = -1

local function refresh()
  live = 0xFB
  for a=0x0D00,0x0F03 do live = (live + r(a)) % 256 end
  if not sram then return end
  -- Domain names vary between cores. Never treat an unrecognized block as a save.
  local ok, text = pcall(function()
    for i=0,7 do
      if memory.read_u8(0x800+i, sram) ~= signature[i+1] then
        return 'SRAM: save signature not found'
      end
    end
    local sum = 0xFB
    for a=0x808,0xA0B do sum = (sum + memory.read_u8(a, sram)) % 256 end
    local stored = memory.read_u8(0xA0C, sram)
    local validity = stored == sum and 'verified' or 'sum mismatch'
    local target = stored == 0x2C and stored == sum and ' TARGET' or ''
    return 'Last save: $'..hex(stored)..' '..validity..target
  end)
  saved_text = ok and text or 'SRAM: unavailable on this core'
end
console.log('Read-only Xardion checksum HUD. WRAM='..wram..'; save domain='..(sram or 'not found'))
console.log('Last save describes stored SRAM, NOT a forecast of the next autosave.')
console.log('Live sum is not predictive: the game updates saved fields before autosaving.')

while true do
  local mode = r(0x05A1)
  local work = r(0x090C)
  -- About once a second at normal speed, plus changes in mode/checksum work byte.
  if ticks % 60 == 0 or mode ~= previous_mode or work ~= previous_work then refresh() end
  gui.text(2, 2, 'Xardion checksum target: $2C')
  gui.text(2, 18, saved_text)
  gui.text(2, 34, 'WRAM $090C: $'..hex(work)..' (can be stale)')
  gui.text(2, 50, 'Live sum: $'..hex(live)..' (NOT a prediction)')
  gui.text(2, 66, 'Scene $'..hex(r(0x05A2))..' | mode $'..hex(mode)..' (03=credits)')
  previous_mode, previous_work = mode, work
  ticks = ticks + 1
  emu.frameadvance()
end
