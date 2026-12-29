-- COMO CACAR: CORRENDO, LURANDO ou PARADO. Vale para quem anda pela rota (na nave, o lider; os MCs vao atras dele).
-- O TargetBot original so deixava a cave andar 150 ms a cada 250 ms: por isso o char andava e parava o tempo todo no meio dos bichos
Pala.usarAba("Cave")
if cfg.huntJeito ~= "correndo" and cfg.huntJeito ~= "lurando" and cfg.huntJeito ~= "parado" then cfg.huntJeito = "lurando" end
if type(cfg.lurarAte) ~= "number" then cfg.lurarAte = 7 end
if type(cfg.lurarResta) ~= "number" then cfg.lurarResta = 2 end
local NOMES = { correndo = "CORRENDO", lurando = "LURANDO", parado = "PARADO" }
local SEGURA = 700 -- ms que a cave pode andar a cada olhada do TargetBot (250 ms): nunca falta no meio do passo

local VIZ = { { 0, -1 }, { 1, 0 }, { 0, 1 }, { -1, 0 }, { 1, -1 }, { 1, 1 }, { -1, 1 }, { -1, -1 } }
local function preso() -- cercado: sem nenhum quadrado livre em volta, so matando para abrir
  local p = pos()
  for _, v in ipairs(VIZ) do
    local t = g_map.getTile({ x = p.x + v[1], y = p.y + v[2], z = p.z })
    if t and t:isWalkable() and not t:hasCreature() then return false end
  end
  return true
end
local matando = false -- lurando: ja juntou, esta matando
Pala.ritmoAgora = "" -- para os testes e para a pagina
local function andar()
  TargetBot.allowCaveBot(SEGURA)
  if g_game.getChaseMode() == 1 then g_game.setChaseMode(0) end -- perseguir o alvo puxaria o char para fora da rota
end
-- true: quem anda agora e a cave. false: fica e luta
function Pala.ritmoDecidir(bichos)
  if cfg.huntJeito == "correndo" then
    if preso() then Pala.ritmoAgora = "cercado, abrindo caminho" return false end
    Pala.ritmoAgora = "correndo"
    return true
  end
  if cfg.huntJeito == "lurando" then
    if bichos >= cfg.lurarAte then matando = true
    elseif bichos <= math.min(cfg.lurarResta, cfg.lurarAte - 1) then matando = false end
    if matando or preso() then Pala.ritmoAgora = "matando " .. bichos return false end
    Pala.ritmoAgora = "juntando " .. bichos
    return true
  end
  Pala.ritmoAgora = "parado, matando " .. bichos
  return false
end
schedule(1200, function()
  local C = TargetBot and TargetBot.Creature
  if not C or not C.walk or C.odinRitmo then return end
  C.odinRitmo = C.walk
  local semLurar, de = nil, nil
  C.walk = function(creature, config, targets)
    if Pala.exetaIndo() then return end
    if CaveBot.isOff() or Pala.naveMC() then return C.odinRitmo(creature, config, targets) end
    if Pala.ritmoDecidir(targets) then return andar() end
    TargetBot.allowCaveBot(0)
    if de ~= config then -- parado para matar: cola ou guarda distancia como o perfil da vocacao manda, mas sem lurar por conta dele
      de, semLurar = config, {}
      for k, v in pairs(config) do semLurar[k] = v end
      semLurar.lure, semLurar.lureCavebot, semLurar.dynamicLure, semLurar.closeLure, semLurar.dynamicLureDelay = false, false, false, false, false
    end
    return C.odinRitmo(creature, semLurar, targets)
  end
end)

local botoes = {}
local function pintar()
  for k, b in pairs(botoes) do Pala.pintar(b, cfg.huntJeito == k) end
  if Pala.ritmoPagina then Pala.ritmoPagina() end
end
function Pala.mudarJeito(j)
  if not NOMES[j] then return end
  cfg.huntJeito, matando = j, false
  Pala.aviso("Cacando " .. NOMES[j] .. (Pala.naveMC() and ". Na nave vale o do lider: mude no " .. tostring(Pala.liderNave()) .. "." or "."), "ok")
  saveConfig()
  pintar()
end

Pala.titulo("Como cacar", true)
do
  local ui = setupUI([[
Panel
  height: 25
  margin-top: 2
  layout:
    type: grid
    cell-size: 57 22
    cell-spacing: 2
    num-columns: 3
]])
  for _, x in ipairs({ { "correndo", "CORRER", "Nunca para: faz a rota sem parar, jogando magia e batendo de passagem" },
    { "lurando", "LURAR", "Anda juntando bichos e para quando tiver o tanto que voce escolher" }, { "parado", "PARAR", "Para no primeiro bicho e so anda depois de matar todos" } }) do
    local b = setupUI("UIWidget\n  font: verdana-11px-antialised\n  text-align: center\n  border-width: 1\n  border-color: #3a3a42\n  background-color: #17171b\n", ui)
    b:setText(x[2]) b:setTooltip(x[3])
    b.onClick = function() Pala.mudarJeito(x[1]) end
    botoes[x[1]] = b
  end
end
local info = Pala.texto("", "#c4c4ce")
Pala.slider("lurarAte", "Juntar ate %d bichos", 2, 15)
Pala.slider("lurarResta", "Andar quando restar %d", 0, 10)
local TXT = { correndo = "Faz a rota sem parar,\nbatendo de passagem", lurando = "Junta os bichos, para,\nmata e segue", parado = "Para em cada bicho\ne mata todos" }
function Pala.ritmoPagina() local t = TXT[cfg.huntJeito] if info:getText() ~= t then info:setText(t) end end
pintar()
macro(1000, pintar)
