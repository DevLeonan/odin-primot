-- MEDIDOR DE HUNTS: vai do templo a cada hunt da fila, caca alguns minutos e anota exp/h, gold/h,
-- players e mortes. E com esses numeros que o piloto escolhe a melhor hunt do seu level.
local DIR = configDir .. "/remoto"
if type(cfg.medir) ~= "table" then cfg.medir = { ativo = false } end
if type(cfg.medidas) ~= "table" then cfg.medidas = {} end
local M = cfg.medir
local log = Pala.logRemoto

local fase, desde, r = "volta", now, nil
local function ir(f) fase, desde = f, now end
local function salvar()
  local ok, s = pcall(json.encode, cfg.medidas)
  g_resources.writeFileContents(OdinPasta .. "/medidas.json", ok and s or tostring(s))
  saveConfig()
end
local function noTemplo() local p = pos() return p.z == 7 and getDistanceBetween(p, { x = 2047, y = 2050, z = 7 }) <= 40 end

function Pala.medindo() return M.ativo end
function Pala.medirParar(motivo)
  M.ativo = false
  if M.autoCave ~= nil then cfg.autoCave, M.autoCave = M.autoCave, nil Pala.refresh("autoCave") if cfg.autoCave and Pala.escolherDeNovo then Pala.escolherDeNovo() end end
  log("MEDIR FIM: " .. motivo)
  Pala.aviso("Medicao das hunts: " .. motivo)
  salvar()
end
function Pala.medir(lista, min, maxMortes)
  if M.autoCave == nil then M.autoCave = cfg.autoCave end
  cfg.autoCave, cfg.afkVoltar = false, false
  Pala.refresh("autoCave")
  M.lista, M.i, M.min, M.ativo, M.mortes, M.maxMortes = lista, 1, min or 4, true, 0, maxMortes or 5
  ir("volta")
  log("MEDIR INICIO: " .. #lista .. " hunts, " .. M.min .. " min cada")
end

local function fechar(motivo)
  local nome = M.lista[M.i]
  local seg = r and math.max(1, (now - r.t) / 1000) or 0
  local m = { quando = os.time(), motivo = motivo, lvl = lvl(), seg = seg }
  if r then
    m.expH = (Pala.expSessao() - r.exp) / seg * 3600
    m.goldH, m.tot = math.max(0, Pala.goldNave() - r.gold) / seg * 3600, true
    m.killsH = ((Pala.kills or 0) - r.kills) / seg * 3600
    m.hpMin, m.mobs, m.players, m.media = r.hpMin, r.mobs, r.players, r.soma / math.max(1, r.n)
  end
  if Pala.grupoNave and Pala.grupoNave() > 1 then m.nave, m.tam = true, (Pala.grupoNave()) end
  local antes = cfg.medidas[nome]
  if motivo == "MORREU" then m.falhouEm = os.time() end
  if motivo == "cavebot parou" and seg >= 60 and (m.expH or 0) > 0 then motivo, m.motivo = "ok", "ok" end -- voce parou no meio, mas ja deu para medir
  if motivo ~= "ok" and motivo ~= "forte demais" and motivo ~= "MORREU" then -- deu errado por outro motivo: nao apaga uma medicao boa
    m.falhas = (antes and antes.falhas or 0) + 1
    if antes and antes.motivo == "ok" then antes.falhas, antes.falhouEm = m.falhas, os.time() m = antes end -- guarda que o reteste deu errado, senao tentaria de novo a cada 15 min
  end
  cfg.medidas[nome] = m
  local p = pos()
  m.onde = p.x .. "," .. p.y .. "," .. p.z
  local l = {}
  for n, q in pairs(m.mobs or {}) do table.insert(l, n .. " " .. q) end
  log(("%s [%s] em " .. m.onde .. " %ds exp/h %.1fkk gold/h %.1fkk kills/h %d hpMin %s tela %.1f | %s | players: %s"):format(nome, motivo, seg, (m.expH or 0) / 1e6,
    (m.goldH or 0) / 1e6, m.killsH or 0, tostring(m.hpMin), m.media or 0, table.concat(l, ", "), table.concat(m.players or {}, ", ")))
  r = nil
  M.i = M.i + 1
  salvar()
  if Pala.compartilharMedida then Pala.compartilharMedida(nome) end
  ir("volta")
end

-- um MC da nave morreu durante o teste: a hunt e forte demais para a nave
function Pala.medirFalhou(motivo) if M.ativo and (fase == "caca" or fase == "indo") then fechar(motivo) end end

local fala = 0
macro(500, function()
  if not M.ativo or hppercent() <= 0 then return end
  local nome = M.lista[M.i]
  if fase == "volta" then
    if noTemplo() and isInPz() then
      if not nome then Pala.medirParar("terminou") if M.depois then CaveBot.setCurrentProfile(M.depois) CaveBot.setOff() Pala.iniciarIda("fim da medicao", true) elseif cfg.autoCave then Pala.iniciarIda("fim do teste") end return end
      if now - desde < 1500 then return end
      if not cfg.rotas[nome] then fechar("sem rota") return end
      Pala.motivoParada = nil
      CaveBot.setCurrentProfile(nome)
      CaveBot.setOff()
      Pala.iniciarIda("medir " .. nome, true)
      return ir("indo")
    end
    if CaveBot.isOn() then CaveBot.setOff() end
    if now - desde > 75000 and not isInPz() then return ir("solta") end
    local fugindo = Pala.recuar()
    if fugindo and TargetBot.isOn() then TargetBot.setOff() elseif not fugindo and not isInPz() and TargetBot.isOff() then TargetBot.setOn() end
    Pala.segurarVenda(8000)
    if not isInFight() and now - fala > 4500 then fala = now say("!templo") end

  elseif fase == "solta" then -- cercado e sem sair da luta: caca mais 30s em outro ponto e tenta de novo
    if TargetBot.isOff() then TargetBot.setOn() end
    if CaveBot.isOff() then CaveBot.setOn() CaveBot.gotoNextWaypointInRange() end
    if now - desde > 30000 then CaveBot.setOff() ir("volta") end

  elseif fase == "indo" then
    if Pala.indo() then
      if now - desde > (Pala.naveOn() and 300000 or 150000) then return fechar("nao chegou: 150s") end
      return
    end
    if now - desde < 2000 then return end
    if CaveBot.isOff() then return fechar("nao chegou: " .. tostring(Pala.motivoParada)) end
    r = { t = now, exp = Pala.expSessao(), gold = Pala.goldNave(), kills = Pala.kills or 0, hpMin = 100, mobs = {}, players = {}, soma = 0, n = 0, mov = now }
    ir("caca")

  elseif fase == "caca" then
    local p = pos()
    if not r.p or getDistanceBetween(r.p, p) > 0 or r.p.z ~= p.z then r.p, r.mov = p, now end
    r.hpMin = math.min(r.hpMin, hppercent())
    local q = 0
    for _, c in ipairs(getSpectators(false)) do
      if c:isMonster() then q = q + 1
        local n = c:getName():lower() r.mobs[n] = (r.mobs[n] or 0) + 1
      elseif c:isPlayer() and not c:isLocalPlayer() and not table.contains(r.players, c:getName()) then table.insert(r.players, c:getName()) end
    end
    r.soma, r.n = r.soma + q, r.n + 1
    if hppercent() < 40 and q >= 2 then return fechar("forte demais") end
    if CaveBot.isOff() and now - desde > 5000 then return fechar("cavebot parou") end
    if now - r.mov > 45000 and q == 0 then return fechar("parado em " .. p.x .. "," .. p.y .. "," .. p.z) end
    if now - r.t > 80000 and (Pala.kills or 0) == r.kills then return fechar("sem monstro") end
    if now - r.t >= M.min * 60000 then return fechar("ok") end
  end
end)

local morto
macro(300, function()
  if not M.ativo then return end
  local janela = modules.game_playerdeath.deathWindow
  if hppercent() > 0 and not janela then morto = nil return end
  if not morto then
    morto = now
    M.mortes = M.mortes + 1
    local pk = Pala.quemMeMatou()
    if fase ~= "volta" then fechar(pk and "morto por " .. pk or "MORREU") end
    cfg.afkVoltar = false
    if M.mortes >= M.maxMortes then Pala.medirParar("mortes demais") end
  elseif janela and now - morto > 3000 then
    morto = now + 10000
    janela.onEnter()
  end
end)
M.maxMortes = 4
if M.ativo then log("medindo: retomando na " .. tostring(M.lista[M.i])) end
