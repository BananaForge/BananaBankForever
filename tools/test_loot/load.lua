-- Lade BananaLoot + Raider im Forever-Stub in .toc-Reihenfolge
dofile("stub.lua")
local REPO = (os.getenv("BB_REPO") or "../../") .. ""
local function toc(dir)
  local list = {}
  for line in io.lines(REPO .. dir .. "/" .. dir .. "_Mainline.toc") do
    if line ~= "" and string.sub(line, 1, 1) ~= "#" and string.find(line, "%.lua$") then list[#list + 1] = line end
  end
  return list
end
local failed = false
function loadAddon(dir)
  for _, f in ipairs(toc(dir)) do
    local chunk, err = loadfile(REPO .. dir .. "/" .. f)
    if not chunk then print("PARSE", dir, f, err) failed = true
    else
      local ok, e = xpcall(function() chunk(dir) end, function(m) return m .. "\n" .. debug.traceback() end)
      if not ok then print("LOAD-FEHLER", dir, f, e) failed = true end
    end
  end
end
loadAddon("BananaLoot")
loadAddon("BananaLootRaider")
print(failed and "== Laden: FEHLER" or "== Laden: ok")
