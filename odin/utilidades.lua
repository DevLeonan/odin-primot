-- UTILIDADES: comida, venda, banco, stamina, exp e bless
Pala.usarAba("Util")
Pala.titulo("Automatico", true)
Pala.switch("comida", "Comer food")
Pala.switch("sellall", "Vender (!sellall)", "Vende TODO o loot da backpack, e mais barato que no NPC")
Pala.slider("sellSeg", "Vender a cada %d seg", 5, 300)
Pala.switch("depositar", "Depositar gold")
Pala.slider("depMin", "Depositar a cada %d min", 1, 60)
Pala.switch("stamina", "Stamina refiller")
Pala.slider("staminaH", "Usar com menos de %d h", 1, 41)
Pala.switch("boost", "Boost de exp", "100% Exp Potion, Bonus Exp Potion ou 50% Exp Egg, um por vez")
Pala.switch("semPotion", "Sem potion: voltar", "Com o CaveBot ligado e nenhuma potion por 10s, para a cave e usa !templo quando sair da luta")
Pala.switch("bless", "Bless ao logar", "Custa 100k")

local FOODS = { 3577, 3578, 3579, 3582, 3583, 3585, 3587, 3592, 3595, 3598, 3600, 3601, 3606, 3607, 3723, 3725, 3731 }
local nextFood = 0
macro(1000, function()
  if not cfg.comida or now < nextFood then return end
  nextFood = now + 5000
  for _, id in ipairs(FOODS) do
    local item = findItem(id)
    if item then
      nextFood = now + 60000
      return g_game.use(item)
    end
  end
end)

-- o servidor recusa comandos muito seguidos: enquanto outro comando importa, a venda espera
local lastSell, lastDep = now, now
local vendaEspera = 0
function Pala.segurarVenda(ms) vendaEspera = math.max(vendaEspera, now + ms) end
local indoTemplo = 0
-- isInPz() NAO serve para saber se chegou no templo: a entrada de cada hunt tambem e area protegida
function Pala.noTemplo()
  return isInPz() and posz() == 7 and getDistanceBetween(pos(), { x = 2047, y = 2050, z = 7 }) <= 30
end
function Pala.naoIrTemplo() indoTemplo = 0 end
function Pala.irTemplo() -- insiste ate chegar (no maximo 40s)
  indoTemplo = now + 40000
  Pala.segurarVenda(40000)
end
local ultimoTemplo = 0
macro(300, function()
  if now > indoTemplo then return end
  if Pala.noTemplo() or hppercent() <= 0 then indoTemplo, vendaEspera = 0, 0 return end
  if now - ultimoTemplo < 3500 or isInFight() and not isInPz() then return end -- em luta, so de dentro da PZ
  if Pala.naveEsperar() then return end
  ultimoTemplo = now
  say("!templo")
end)
macro(1000, function()
  if cfg.sellall and now >= vendaEspera and not cfg.vendaTravada and not isInPz() and now - lastSell >= cfg.sellSeg * 1000 - 500 then
    lastSell = now
    if Pala.temProtegido() then return end -- item protegido na backpack: nao vende
    Pala.vendeuEm = now
    return say("!sellall")
  end
  if cfg.depositar and now - lastDep >= cfg.depMin * 60000 then
    lastDep = now
    say("!depositall")
  end
end)

macro(3000, function()
  if not cfg.stamina or cfg.staminaAuto or stamina() >= cfg.staminaH * 60 then return end
  local item = findItem(11372) or findItem(11588) -- Full (infinito) primeiro
  if item then g_game.useWith(item, player) end
end)

local BOOSTS = { { 42634, 30 }, { 38816, 60 }, { 18579, 30 } } -- id, minutos
macro(3000, function()
  if not cfg.boost or isInPz() or not Pala.alvo() then return end
  if os.time() < (cfg.boostAte or 0) then return end
  for _, b in ipairs(BOOSTS) do
    local item = findItem(b[1])
    if item then
      cfg.boostAte = os.time() + b[2] * 60
      g_game.use(item)
      return Pala.aviso("Boost de exp usado (" .. b[2] .. " min).")
    end
  end
end)

if cfg.bless then
  schedule(3000, function() say("!bless") end)
end

-- acabou a potion: para a cave e volta (so conta o que esta em backpack aberta)
local POTS = { 48224, 33195, 7642, 236, 237, 266, 268, 238, 33194, 48225, 239, 7643, 33196, 48226 }
local semDesde
-- a potion pode estar numa mochila que nao esta aberta agora: a cura usa pelo id e o servidor acha. Entao "acabou" e so quando ele
-- esta PRECISANDO, tenta e o servidor nao usa nenhuma
local usouPot = -1e9
onTextMessage(function(_, t) if t:find("^Using ") and t:lower():find("potion") then usouPot = now end end)
macro(1000, function()
  if not cfg.semPotion or CaveBot.isOff() or not Pala.temBackpackAberta() then semDesde = nil return end
  if itemAmount(cfg.potHpItem) > 0 or itemAmount(cfg.potMpItem) > 0 then semDesde = nil return end
  for _, id in ipairs(POTS) do
    if itemAmount(id) > 0 then semDesde = nil return end
  end
  if now - usouPot < 30000 or hppercent() > cfg.potHp and manapercent() > cfg.potMp then semDesde = nil return end
  semDesde = semDesde or now
  if now - semDesde >= 10000 then
    semDesde = nil
    Pala.voltarTemplo("sem potion", "parar")
  end
end)
