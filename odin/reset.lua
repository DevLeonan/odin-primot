-- RESET: progresso, previsao, aviso e botao com confirmacao
Pala.usarAba("Util")
Pala.titulo("Reset")
Pala.slider("resets", "Ja tenho %d resets", 0, 30)
Pala.switch("avisoReset", "Avisar o reset")
Pala.switch("autoReset", "Reset automatico", "Chegou no level: volta ao templo, usa !reset e vai cacar de novo. Confira antes o numero de resets no slider")

-- tabela do site: resets 1 a 5 no level 1000, do 6 em diante no 1200
local function levelNecessario() return cfg.resets < 5 and 1000 or 1200 end

Pala.botao("!checkreset", function() say("!checkreset") end)

local confirmar = 0
local botao = Pala.botao("RESETAR", function() end)
botao.onClick = function()
  if lvl() < levelNecessario() then
    return Pala.aviso("Faltam " .. (levelNecessario() - lvl()) .. " levels para o proximo reset.")
  end
  if not isInPz() then return Pala.aviso("Voce precisa estar em PZ para resetar.") end
  if now > confirmar then
    confirmar = now + 5000
    botao:setText("CONFIRMAR RESET?")
    schedule(5000, function() botao:setText("RESETAR") end)
    return
  end
  confirmar = 0
  botao:setText("RESETAR")
  say("!reset")
end

-- exp total de um level (com fracao)
local function expDoLevel(l) return 50 / 3 * (l ^ 3 - 6 * l ^ 2 + 17 * l - 12) end
local function expAtual()
  local l = lvl()
  local base = expDoLevel(l)
  return base + (expDoLevel(l + 1) - base) * player:getLevelPercent() / 100
end

local function curto(n)
  if n >= 1e9 then return string.format("%.2fkkk", n / 1e9) end
  if n >= 1e6 then return string.format("%.1fkk", n / 1e6) end
  if n >= 1e3 then return string.format("%.0fk", n / 1e3) end
  return tostring(math.floor(n))
end

-- rate de exp por level (tabela do site): a previsao tem que contar que ele cai no caminho
local RATES = { { 100, 100 }, { 150, 50 }, { 200, 30 }, { 300, 15 }, { 400, 12 }, { 500, 10 }, { 600, 7 }, { 700, 6 }, { 800, 5 },
  { 900, 4 }, { 1000, 3 }, { 1200, 2 }, { 1400, 1.5 }, { 1800, 1.2 }, { 2000, 0.5 }, { 2300, 0.35 }, { 99999, 0.2 } }
function Pala.rateExp(l)
  for _, r in ipairs(RATES) do if l <= r[1] then return r[2] end end
end
local function horasAte(meta, exp, porHora)
  local base, h = porHora / Pala.rateExp(lvl()), 0
  for _, r in ipairs(RATES) do
    local fim = expDoLevel(math.min(r[1] + 1, meta))
    if fim > exp then h, exp = h + (fim - exp) / (base * r[2]), fim end
    if r[1] >= meta then break end
  end
  return h
end

Pala.stats = {}
Pala.levelReset = levelNecessario
Pala.expAtual = expAtual
Pala.expDoLevel = expDoLevel

local amostras, levelAntes, proximoAviso = {}, lvl(), 0
local rastreador = macro(1000, function()
  local l = lvl()
  -- caiu para o 150 logo depois de poder resetar: foi reset
  if levelAntes >= 1000 and l == 150 then
    cfg.resets = math.min(30, cfg.resets + 1)
    amostras = {}
    Pala.conquista("RESET " .. cfg.resets .. " COMPLETO!")
    Pala.aviso("Reset " .. cfg.resets .. " feito! Confira suas potions e magias do level 150.")
  end
  levelAntes = l

  local meta = levelNecessario()
  if cfg.avisoReset and cfg.resets < 30 and l >= meta and now > proximoAviso then
    proximoAviso = now + 300000
    playAlarm()
    schedule(3000, stopSound)
    Pala.aviso("Level " .. l .. ": voce ja pode fazer o reset " .. (cfg.resets + 1) .. "!")
  end

  -- exp/h pelos ultimos 15 minutos
  local e = expAtual()
  if #amostras == 0 or now - amostras[#amostras].t >= 10000 then
    table.insert(amostras, { t = now, e = e })
    if now - amostras[1].t > 900000 then table.remove(amostras, 1) end
  end
  local dt = now - amostras[1].t
  local porHora = dt >= 60000 and math.max(0, (e - amostras[1].e) * 3600000 / dt) or 0

  local falta = expDoLevel(meta) - e
  local previsao = "--"
  if falta <= 0 then previsao = "PRONTO!"
  elseif porHora > 0 then
    local h = horasAte(meta, e, porHora)
    previsao = h > 99 and math.floor(h) .. "h" or string.format("%dh%02d", math.floor(h), math.floor(h % 1 * 60))
  end
  Pala.stats = { level = l, meta = meta, porHora = curto(porHora), previsao = previsao }
end)
rastreador.palaTrava = true -- so mede; continua durante a pausa
