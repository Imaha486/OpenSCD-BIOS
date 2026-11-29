-- MAME autoboot script: run N frames, press RUN periodically early on, dump results.
local out = os.getenv("T_OUT") or "/tmp/t"
local frames = tonumber(os.getenv("T_FRAMES") or "900")
local keys = os.getenv("T_KEYS") or ""   -- "frame:button,frame:button"
local logscsi = os.getenv("T_SCSI")
local mach = manager.machine
local cpu = mach.devices[":maincpu"]
local mem = cpu.spaces["program"]
local f = 0
local sched = {}
local sched2 = {}
local syncf = nil
for fr, b in string.gmatch(os.getenv("T_KEYS2") or "", "(%d+):([^,]+)") do sched2[tonumber(fr)] = b end
for fr, b in string.gmatch(keys, "(%d+):([^,]+)") do sched[tonumber(fr)] = b end
local fields = {}
for tag, port in pairs(mach.ioport.ports) do
  for name, fld in pairs(port.fields) do fields[name] = fld end
end
if os.getenv("T_LISTPORTS") then for n,_ in pairs(fields) do print("FIELD", n) end end
local held = {}
local mspec, mx, my = nil, 0, 0
if os.getenv("T_MOUSE") then mspec = {} for v in string.gmatch(os.getenv("T_MOUSE"), "[^,]+") do mspec[#mspec + 1] = tonumber(v) end end
local scsilog
if logscsi then
  scsilog = io.open(out .. ".scsi", "w")
  tap = mem:install_write_tap(0x1ff800, 0x1ff80f, "scsi", function(off, data, mask)
    local a = off & 15
    if a == 1 or a == 0 or a == 4 or a >= 8 then
      scsilog:write(string.format("%d W%X=%02X pc=%04X\n", f, a, data & 0xff, cpu.state["PC"].value))
    end
  end)
end


if os.getenv("T_NOREQ") then
  nrtap = mem:install_read_tap(0x1ff800, 0x1ff800, "noreq", function(off, data, mask)
    local v = data & 0xff
    if (v & 0xB8) == 0x98 or (v & 0xB8) == 0xB8 then return (data & ~0x40) end
  end)
end

if os.getenv("T_R8T") then
  local hist, lastt, lastpc = {}, nil, 0
  r8tap = mem:install_read_tap(tonumber(os.getenv("T_R8T")), tonumber(os.getenv("T_R8T")), "r8t", function(off, data, mask)
    local t = mach.time:as_ticks(7159090)
    local pc = cpu.state["PC"].value
    if lastt then
      local d = t - lastt
      if d < 400 then local k = string.format("%04X %d", pc, d); hist[k] = (hist[k] or 0) + 1 end
    end
    lastt = t
  end)
  r8flush = function()
    local fo = io.open(out .. ".r8t", "w")
    for k, v in pairs(hist) do fo:write(k .. " " .. v .. "\n") end
    fo:close()
  end
end

-- T_D9WAIT=<n>,<value> : after a D9 (play) command has been sent, the next n reads of $1800 return <value>
if os.getenv("T_D9WAIT") then
  local n0, val = os.getenv("T_D9WAIT"):match("(%d+),(%x+)")
  n0 = tonumber(n0); val = tonumber(val, 16)
  local cnt, left, isd9 = 0, 0, false
  d9w = mem:install_write_tap(0x1ff801, 0x1ff801, "d9w", function(off, data, mask)
    local v = data & 0xff
    if cnt == 0 then
      if v == 0xD9 then isd9 = true; cnt = 9 elseif v == 0x81 then isd9 = false end
    elseif isd9 then
      cnt = cnt - 1
      if cnt == 0 then left = n0; isd9 = false end
    end
  end)
  d9r = mem:install_read_tap(0x1ff800, 0x1ff800, "d9r", function(off, data, mask)
    if left > 0 then left = left - 1; return val end
  end)
end
if os.getenv("T_BUS") then
  local bl = io.open(out .. ".bus", "w")
  local last, cnt = nil, 0
  local function emit(l)
    if l == last then cnt = cnt + 1 return end
    if last then bl:write(last .. (cnt > 1 and (" x" .. cnt) or "") .. "\n") end
    last, cnt = l, 1
  end
  local b0 = tonumber(os.getenv("T_BUS"))
  bwtap = mem:install_write_tap(0x1ff800, 0x1ff80f, "busw", function(off, data, mask)
    if f >= b0 then if busf ~= f then busf = f emit("F " .. f) end emit(string.format("W%X=%02X", off & 15, data & 0xff)) end
  end)
  brtap = mem:install_read_tap(0x1ff800, 0x1ff80f, "busr", function(off, data, mask)
    if f >= b0 then if busf ~= f then busf = f emit("F " .. f) end emit(string.format("R%X=%02X", off & 15, data & 0xff)) end
  end)
  busflush = function() emit("END") bl:flush() end
end
local snaps = {}
for fr in string.gmatch(os.getenv("T_SNAPS") or "", "(%d+)") do snaps[tonumber(fr)] = true end
local trf = tonumber(os.getenv("T_TRACE") or "0")
if logscsi then
  rtap = mem:install_read_tap(0x1ff80a, 0x1ff80a, "adr", function(off, data, mask)
    scsilog:write(string.format("%d RA=%02X pc=%04X\n", f, data & 0xff, cpu.state["PC"].value))
  end)
  if os.getenv("T_VCE") then
  vtap = mem:install_read_tap(0x1fe404, 0x1fe405, "vce", function(off, data, mask)
    scsilog:write(string.format("%d RV%d=%02X\n", f, off & 1, data & 0xff))
  end)
  end
end
if os.getenv("T_CALLS") then
  local cl = io.open(out .. ".calls", "w")
  local c0 = tonumber(os.getenv("T_CALLS"))
  ctap = mem:install_read_tap(0x0000, 0x00f2, "calls", function(off, data, mask)
    if off % 3 == 0 and f >= c0 and cpu.state["PC"].value == 0xE000 + off then
      local z = ""
      for i = 0xf8, 0xff do z = z .. string.format("%02X", mem:read_u8(0x1f0000 + i)) end
      cl:write(string.format("%d %04X A=%02X X=%02X Y=%02X r=%s cc=%02X\n", f, 0xE000 + off,
        cpu.state["A"].value, cpu.state["X"].value, cpu.state["Y"].value, z, mem:read_u8(0x1f021f)))
    end
  end)
end
if os.getenv("T_ROMRD") then
  local rl = io.open(out .. ".romrd", "w")
  local seen = {}
  rrtap = mem:install_read_tap(0x0000, 0x3ffff, "romrd", function(off, data, mask)
    local pc = cpu.state["PC"].value
    if pc < 0xE000 and f > 210 then
      local k = off * 65536 + pc
      if not seen[k] then seen[k] = true
        rl:write(string.format("%d rom=%05X pc=%04X data=%02X\n", f, off, pc, data & 0xff)) end
    end
  end)
end
local pal = {}
local paladr, pallo = 0, 0
local palpc = {}
if os.getenv("T_PAL") then
  for i = 0, 511 do pal[i] = 0; palpc[i] = 0 end
  ptap = mem:install_write_tap(0x1fe400, 0x1fe407, "pal", function(off, data, mask)
    local a = off & 7; data = data & 0xff
    if a == 2 then paladr = (paladr & 0x100) | data
    elseif a == 3 then paladr = (paladr & 0xff) | ((data & 1) << 8)
    elseif a == 4 then pallo = data; pal[paladr] = (pal[paladr] & 0x100) | data; palpc[paladr] = cpu.state["PC"].value
    elseif a == 5 then pal[paladr] = (pal[paladr] & 0xff) | ((data & 1) << 8); palpc[paladr] = cpu.state["PC"].value; paladr = (paladr + 1) & 0x1ff end
  end)
end
local vram, vreg, var_, vlo = {}, {}, 0, 0
if os.getenv("T_VRAM") then
  for i = 0, 0xffff do vram[i] = 0 end
  for i = 0, 31 do vreg[i] = 0 end
  local function vdcw(off, data, mask)
    local a = off & 3; data = data & 0xff
    if a == 0 then var_ = data & 31
    elseif a == 2 then vreg[var_] = (vreg[var_] & 0xff00) | data
    elseif a == 3 then
      vreg[var_] = (vreg[var_] & 0xff) | (data << 8)
      if var_ == 2 then
        vram[vreg[0] & 0xffff] = vreg[2]
        local inc = ({1, 32, 64, 128})[((vreg[5] >> 11) & 3) + 1]
        vreg[0] = (vreg[0] + inc) & 0xffff
      elseif var_ == 0x12 then
        local s_, d_, n = vreg[0x10], vreg[0x11], vreg[0x12] + 1
        local si = ((vreg[0x0f] & 4) ~= 0) and -1 or 1
        local di = ((vreg[0x0f] & 8) ~= 0) and -1 or 1
        for i = 1, n do vram[d_ & 0xffff] = vram[s_ & 0xffff]; s_ = s_ + si; d_ = d_ + di end
      end
    end
  end
  vtap2 = mem:install_write_tap(0x1fe000, 0x1fe003, "vdc", vdcw)
  if cpu.spaces["io"] then vtap3 = cpu.spaces["io"]:install_write_tap(0, 3, "vdcio", vdcw) end
end
if os.getenv("T_RASTER") then
  -- where on the screen the program (not the BIOS) writes the scroll registers
  local rl = io.open(out .. ".ras", "w")
  local r0 = tonumber(os.getenv("T_RASTER")) or 0
  local scr = manager.machine.screens[":screen"]
  local rar = 0
  local function rw(off, data, mask)
    local a = off & 3
    if a == 0 then rar = data & 31 return end
    local pc = cpu.state["PC"].value
    if f >= r0 and pc < 0xE000 and (rar == 7 or rar == 8) and a == 2 then
      local t = manager.machine.time:as_double()
      if rasf ~= f then rasf = f rast0 = t end      -- time of the first such write of the frame
      rl:write(string.format("%d %d %.4f %04X %02X\n", f, rar, t * 15734.26, pc, data & 0xff))
    end
  end
  rtap1 = mem:install_write_tap(0x1fe000, 0x1fe003, "rasm", rw)
  if cpu.spaces["io"] then rtap2 = cpu.spaces["io"]:install_write_tap(0, 3, "rasio", rw) end
  rasflush = function() rl:close() end
end
if os.getenv("T_TMRLOG") then
  local tl = io.open(out .. ".tmr", "w")
  tmtap = mem:install_write_tap(0x1fec00, 0x1fec01, "tmrw", function(off, data, mask)
    tl:write(string.format("%d T%d=%02X pc=%04X\n", f, off & 1, data & 0xff, cpu.state["PC"].value))
  end)
  imtap = mem:install_write_tap(0x1ff402, 0x1ff403, "irqw", function(off, data, mask)
    tl:write(string.format("%d I%d=%02X pc=%04X\n", f, off & 3, data & 0xff, cpu.state["PC"].value))
  end)
  tmflush = function() tl:close() end
end
if os.getenv("T_VLOG") then
  local a0, a1 = string.match(os.getenv("T_VLOG"), "(%d+),(%d+)")
  a0 = tonumber(a0); a1 = tonumber(a1)
  local vl = io.open(out .. ".vlog", "w")
  vltap = mem:install_write_tap(0x1fe000, 0x1fe003, "vlog", function(off, data, mask)
    if f >= a0 and f <= a1 then
      vl:write(string.format("%d W%d=%02X pc=%04X P=%02X\n", f, off & 3, data & 0xff, cpu.state["PC"].value, cpu.state["P"].value))
    end
  end)
  if cpu.spaces["io"] then vitap = cpu.spaces["io"]:install_write_tap(0, 3, "vlogio", function(off, data, mask)
    if f >= a0 and f <= a1 then
      vl:write(string.format("%d W%d=%02X pc=%04X P=ST\n", f, ({[0]=0,[1]=0,[2]=2,[3]=3})[off & 3], data & 0xff, cpu.state["PC"].value))
    end
  end) end
  vctap = mem:install_write_tap(0x1fe400, 0x1fe400, "vlogc", function(off, data, mask)
    if f >= a0 and f <= a1 then vl:write(string.format("%d C%d=%02X pc=%04X P=00\n", f, off & 7, data & 0xff, cpu.state["PC"].value)) end
  end)
  vrtap = mem:install_read_tap(0x1fe000, 0x1fe003, "vlogr", function(off, data, mask)
    if f >= a0 and f <= a1 then
      vl:write(string.format("%d R%d=%02X pc=%04X P=%02X\n", f, off & 3, data & 0xff, cpu.state["PC"].value, cpu.state["P"].value))
    end
  end)
end
if os.getenv("T_BRAMW") then
  local bl = io.open(out .. ".bramw", "w")
  bwtap = mem:install_write_tap(0x1ee000, 0x1ee7ff, "bramw", function(off, data, mask)
    bl:write(string.format("%d W %04X=%02X pc=%04X\n", f, off & 0x7ff, data & 0xff, cpu.state["PC"].value))
  end)
  bwtap2 = mem:install_write_tap(0x1ff807, 0x1ff807, "bramu", function(off, data, mask)
    bl:write(string.format("%d UNLOCK %02X pc=%04X\n", f, data & 0xff, cpu.state["PC"].value))
  end)
end
if os.getenv("T_PSG") then
  local pl = io.open(out .. ".psg", "w")
  pstap = mem:install_write_tap(0x1fe800, 0x1fe809, "psg", function(off, data, mask)
    pl:write(string.format("%d %X=%02X i=%d us=%d\n", f, off & 15, data & 0xff, mem:read_u8(0x1f0241), math.floor(mach.time:as_double() * 1000000)))
  end)
end
emu.register_frame_done(function()
  f = f + 1
  if snaps[f] then mach.video:snapshot() end
  if trf > 0 and f == trf then
    mach.debugger:command("trace " .. out .. ".tr,maincpu,noloop")
  end
  for n, t in pairs(held) do
    if f >= t then fields[n]:set_value(0); held[n] = nil end
  end
  if mspec then                         -- T_MOUSE=first,last,dx,dy : move the mouse every frame
    if f >= mspec[1] and f <= mspec[2] then
      mx = (mx + mspec[3]) & 0xff; my = (my + mspec[4]) & 0xff
      if fields["Mouse X"] then fields["Mouse X"]:set_value(mx) end
      if fields["Mouse Y"] then fields["Mouse Y"]:set_value(my) end
    end
  end
  local b = sched[f]
  if b then
    for one in string.gmatch(b, "[^+]+") do
      if fields[one] then fields[one]:set_value(1); held[one] = f + 4 end
    end
  end
  if not syncf and mem:read_u8(0x102000) == 0xA5 then syncf = f end
  if syncf then
    local bb = sched2[f - syncf]
    if bb then
      for one in string.gmatch(bb, "[^+]+") do
        if fields[one] then fields[one]:set_value(1); held[one] = f + 4 end
      end
    end
  end
  if f == frames then
    mach.video:snapshot()
    local fo = io.open(out .. ".ram", "wb")
    local t = {}
    for i = 0, 0x1fff do t[#t+1] = string.char(mem:read_u8(0x1f0000 + i)) end
    for i = 0, 0x1fff do t[#t+1] = string.char(mem:read_u8(0x102000 + i)) end
    fo:write(table.concat(t)); fo:close()
    if os.getenv("T_PAL") then
      local pf = io.open(out .. ".pal", "w")
      for i = 0, 511 do pf:write(string.format("%03X %03X %04X\n", i, pal[i], palpc[i])) end
      pf:close()
    end
    if os.getenv("T_VRAM") then
      local vf = io.open(out .. ".vram", "wb"); local t = {}
      for i = 0, 0x7fff do t[#t+1] = string.char(vram[i] & 0xff, vram[i] >> 8) end
      vf:write(table.concat(t)); vf:close()
      local rf = io.open(out .. ".vreg", "w")
      for i = 0, 19 do rf:write(string.format("R%02X=%04X\n", i, vreg[i])) end
      rf:close()
    end
    do
      local cf = io.open(out .. ".cdram", "wb"); local t = {}
      for i = 0, 0xffff do t[#t+1] = string.char(mem:read_u8(0x100000 + i)) end
      cf:write(table.concat(t)); cf:close()
    end
    if os.getenv("T_SCDRAM") then
      local cf = io.open(out .. ".scdram", "wb"); local t = {}
      for i = 0, 0x2ffff do t[#t+1] = string.char(mem:read_u8(0xd0000 + i)) end
      cf:write(table.concat(t)); cf:close()
    end
    local st = io.open(out .. ".state", "w")
    for k, v in pairs(cpu.state) do st:write(k, "=", string.format("%X", v.value), "\n") end
    st:close()
    if busflush then busflush() end
    if tmflush then tmflush() end
    if rasflush then rasflush() end
    if r8flush then r8flush() end
    if scsilog then scsilog:close() end
    mach:exit()
  end
end)
