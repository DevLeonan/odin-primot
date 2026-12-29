-- VIGIA (28/12): o bot do lider parou sozinho as 13:23 com o client aberto e a nave ficou 8 min esperando.
-- Dois jeitos de parar: (1) o laco do bot morre com um erro grave; (2) a fila de tempo do client emperra: dano e fala ficam congelados
-- no mapa, os botoes ainda clicam, mas nada agendado roda. Sem sinal de vida por 15 s, anota em erro.txt e:
-- primeiro toca o bot pelas mensagens que chegam do servidor (serve para o 2); se nao voltar, religa (serve para o 1). No maximo 4 por hora.
local gb, raiz = modules.game_bot, modules.corelib
local cfg = storage.pala
local PASTA = OdinPasta
local jogo, arq = g_game, g_resources
local token = {}
gb.odinVigia = token
gb.odinBate = raiz.g_clock.millis()
gb.odinBateOS = os.time()
gb.odinEstava = nil
gb.odinReligou = gb.odinReligou or {}

local function memoria()
  local ok, kb = pcall(function() return raiz.collectgarbage("count") end)
  return ok and type(kb) == "number" and math.floor(kb / 1024) or -1
end
local function guardar(nome, texto)
  pcall(function()
    local f = PASTA .. "/" .. nome
    local t = arq.fileExists(f) and arq.readFileContents(f) or ""
    if #t > 20000 then t = t:sub(-12000) end
    arq.writeFileContents(f, t .. os.date("%d/%m %H:%M:%S") .. "  " .. texto .. "\n")
  end)
end
-- todo erro que o client mostra na janela do bot vai tambem para o arquivo
gb.odinErro = nil
if type(gb.onError) == "function" and not gb.odinOnError then
  gb.odinOnError = gb.onError
  gb.onError = function(m)
    gb.odinErro = tostring(m)
    if gb.odinGuarda then gb.odinGuarda(gb.odinErro) end
    return gb.odinOnError(m)
  end
end
local ultimo, quando = nil, 0
gb.odinGuarda = function(m)
  local t = raiz.g_clock.millis()
  if m == ultimo and t - quando < 60000 then return end -- o mesmo erro repetido nao enche o arquivo
  ultimo, quando = m, t
  guardar("erro.txt", "erro: " .. m:sub(1, 400) .. " | memoria " .. memoria() .. " MB")
end

macro(1000, function()
  gb.odinBate = raiz.g_clock.millis()
  gb.odinBateOS = os.time()
  gb.odinEstava = Pala.viagem() or Pala.cacando() and "cave" or nil
end)
macro(600000, function() guardar("memoria.txt", memoria() .. " MB, bot ligado ha " .. math.floor((now - (token.t or now)) / 60000) .. " min") end)
token.t = now

local eu = player:getName()
local function ligado()
  local ok, r = pcall(function()
    local s = (raiz.g_settings.getNode("bot") or {})[eu .. "_" .. jogo.getClientVersion()]
    return s ~= nil and (s.enabled == true or s.enabled == "true")
  end)
  return ok and r
end
-- religa o bot e continua a cacada
local function religar(como)
  local l, h = {}, os.time()
  for _, x in ipairs(gb.odinReligou) do if h - x < 3600 then l[#l + 1] = x end end
  gb.odinReligou = l
  if #l >= 4 then
    if not token.cheio then token.cheio = true guardar("erro.txt", "parou de novo, ja religuei 4 vezes nesta hora: deixo parado") end
    return
  end
  l[#l + 1] = h
  guardar("erro.txt", "o bot parou sozinho: religando (" .. como .. "). Ultimo erro: " .. tostring(gb.odinErro) .. " | memoria " .. memoria() .. " MB")
  local para = gb.odinEstava
  cfg.retomar = para and { t = h, depois = para } or nil
  if para == "cave" then cfg.querCacar = true end
  pcall(OdinSalvar)
  gb.odinVigia = nil
  pcall(function() raiz.collectgarbage() end)
  gb.refresh()
end

-- (1) pelo relogio do client
local faltas, antes = 0, raiz.g_clock.millis()
local function vigiar()
  if gb.odinVigia ~= token or not jogo.isOnline() then return end -- outro bot carregou, ou saiu do jogo
  local t = raiz.g_clock.millis()
  local travou = t - antes > 9000 -- foi a janela inteira que travou, nao o bot
  antes = t
  if travou or t - gb.odinBate < 4000 then faltas = 0 else faltas = faltas + 1 end
  if faltas >= 5 then
    if ligado() then religar("relogio") end
    if gb.odinVigia ~= token then return end
    faltas = 0
  end
  raiz.scheduleEvent(vigiar, 3000)
end
raiz.scheduleEvent(vigiar, 3000)

-- (2) pelas mensagens do servidor: funciona mesmo com a fila de tempo emperrada
local dentro, desde, ultimaBomba, relogio0 = false, nil, 0, 0
local function pulso()
  if dentro or token.cheio or gb.odinVigia ~= token then return end
  local h = os.time()
  if h - gb.odinBateOS < 15 and not desde then return end
  if h - gb.odinBateOS < 0 then gb.odinBateOS = h return end -- mudaram a hora do Windows
  local t = raiz.g_clock.millis()
  if not desde then
    if not ligado() then gb.odinBateOS = h return end
    desde, relogio0 = h, t
    guardar("erro.txt", "sem sinal de vida ha " .. h - gb.odinBateOS .. " s, relogio do client andou " .. t - gb.odinBate .. " ms: tocando o bot pelas mensagens do servidor | memoria " .. memoria() .. " MB")
  end
  -- o bot voltou a andar pela fila normal: para de tocar
  if token.normal and token.normal > desde then desde = nil return end
  if h - gb.odinBateOS >= 25 then -- nem tocando ele anda
    if t == relogio0 and not token.parou then token.parou = true guardar("erro.txt", "o relogio do client esta parado: so fechando e abrindo a janela") end
    if t ~= relogio0 then desde = nil religar("mensagens") end
    return
  end
  if t - ultimaBomba < 50 then return end
  ultimaBomba = t
  dentro = true
  pcall(gb.check)
  dentro = false
end
-- roda so pela fila normal: prova que ela voltou
local function prova()
  if gb.odinVigia ~= token or not jogo.isOnline() then return end
  token.normal = os.time()
  raiz.scheduleEvent(prova, 2000)
end
raiz.scheduleEvent(prova, 2000)
onTextMessage(pulso)
onTalk(pulso)
onCreaturePositionChange(pulso)
onCreatureHealthPercentChange(pulso)
onKeyDown(pulso)
