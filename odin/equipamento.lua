-- EQUIPAMENTO: amuleto e anel de emergencia, reposicao de flecha/bolt
Pala.usarAba("Util")
Pala.titulo("Amuleto de emergencia")
Pala.switch("ssa", "Trocar amuleto")
Pala.slider("ssaHp", "Equipar com HP <= %d%", 5, 95)
Pala.slider("ssaVolta", "Voltar com HP >= %d%", 10, 100)
Pala.itens("ssaItem", "amuletoNormal", "Emergencia", "Normal")

Pala.titulo("Anel de emergencia")
Pala.switch("ring", "Trocar anel")
Pala.slider("ringHp", "Equipar com HP <= %d%", 5, 95)
Pala.slider("ringVolta", "Voltar com HP >= %d%", 10, 100)
Pala.itens("ringItem", "ringNormal", "Emergencia", "Normal")

Pala.titulo("Municao")
Pala.switch("ammo", "Repor municao")
Pala.slider("ammoMin", "Repor com menos de %d", 5, 95)

local nextEquip = 0
local function wearing(slot, id)
  local item = getInventoryItem(slot)
  return item and (item:getId() == id or item:getId() == getActiveItemId(id))
end
local function equip(slot, id)
  if id < 100 or wearing(slot, id) then return end
  local item = findItem(id)
  if not item then return end
  moveToSlot(item, slot, 1)
  nextEquip = now + 300
end

macro(100, function()
  if now < nextEquip or hppercent() <= 0 then return end
  local hpp = hppercent()
  -- em pvp usa um limite mais alto, mesmo com a troca normal desligada
  local pvp = cfg.pvpEquip and Pala.emPvp
  local ssaHp, ringHp = pvp and math.max(cfg.ssaHp, cfg.pvpEquipHp) or cfg.ssaHp, pvp and math.max(cfg.ringHp, cfg.pvpEquipHp) or cfg.ringHp
  if cfg.ssa or pvp then
    if hpp <= ssaHp then equip(SlotNeck, cfg.ssaItem)
    elseif hpp >= math.max(cfg.ssaVolta, ssaHp + 1) then equip(SlotNeck, cfg.amuletoNormal) end
  end
  if (cfg.ring or pvp) and not cfg.eRing and now >= nextEquip then -- com o ENERGY RING ligado, quem cuida do dedo e o ring.lua
    if hpp <= ringHp then equip(SlotFinger, cfg.ringItem)
    elseif hpp >= math.max(cfg.ringVolta, ringHp + 1) then equip(SlotFinger, cfg.ringNormal) end
  end
end)

local avisouAmmo = 0
macro(500, function()
  if not cfg.ammo or cfg.voc ~= "RP" then return end
  local slot = getAmmo()
  local count = 0
  if slot then
    if not slot:isStackable() then return end
    cfg.ammoId, count = slot:getId(), slot:getCount()
  end
  if cfg.ammoId < 100 or count >= (cfg.infinito and 1 or cfg.ammoMin) then return end
  local item = findItem(cfg.ammoId)
  if item then
    moveToSlot(item, SlotAmmo, math.min(100 - count, item:getCount()))
  elseif now > avisouAmmo then
    avisouAmmo = now + 60000
    Pala.aviso("Municao acabando! Restam " .. count .. ".")
  end
end)
