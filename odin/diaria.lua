-- MISSAO DIARIA: "[Daily Task] Sua missao atual: Dawnfire Asura, Hellspawn, Midnight Asura [0/10000]. Recompensas: +5 Level , 10 Boss Coin, ..."
-- O servidor manda essa linha quando o char entra no jogo. Uma missao paga mais Boss Coin que 15 bosses, entao ela passa na frente das tasks e do gold:
-- enquanto algum char da nave tiver missao aberta e a hunt dela estiver livre, o piloto caca la. PvP, socorro e bosses continuam na frente dela.
if cfg.diariaOn == nil then cfg.diariaOn = true end
if type(cfg.diaria) ~= "table" then cfg.diaria = {} end
local VALE = 93600 -- 26 h sem o servidor repetir a missao: ja e outro dia
local function hora() return os.time() end
local function D() if type(cfg.diaria) ~= "table" then cfg.diaria = {} end return cfg.diaria end
local vistas, nVistas = {}, 0
local function anota(t) Pala.arquivo("diaria.txt", t) end

-- cada frase nova do servidor sobre a missao fica guardada: e assim que se descobre como ele avisa o progresso e o fim
local function guardar(t)
  local k = t:gsub("%d+", "#")
  if vistas[k] and now - vistas[k] < 600000 or nVistas > 200 then return end
  vistas[k], nVistas = now, nVistas + 1
  anota("servidor: " .. t:sub(1, 300))
end
local function aberta() -- a minha missao que ainda vale
  local d = D()
  if type(d.bichos) ~= "table" or d.feita or hora() - (tonumber(d.em) or 0) > VALE or (d.total or 0) <= 0 then return end
  return d
end
local function fechar(motivo)
  local d = D()
  if d.feita then return end
  d.feita, d.feitaEm, d.feito = true, hora(), d.total
  anota("FEITA: " .. motivo)
  Pala.aviso("MISSAO DIARIA PRONTA! " .. (d.coins and d.coins .. " boss coins." or ""), "ok")
  saveConfig()
end
function Pala.diariaLer(t)
  if type(t) ~= "string" or #t > 600 then return end
  local l = t:lower()
  if not l:find("daily task", 1, true) and not l:find("[daily", 1, true) and not l:find("[diari", 1, true) then return end
  guardar(t)
  local d = D()
  local lista, a, b = t:match("atual:%s*(.-)%s*%[(%d+)%s*/%s*(%d+)%]")
  if lista and #lista > 1 then
    local bichos = {}
    for n in lista:gmatch("[^,]+") do n = n:gsub("^%s+", ""):gsub("%s+$", ""):lower() if n ~= "" then bichos[#bichos + 1] = n end end
    local id = table.concat(bichos, ",") .. ":" .. b
    a, b = tonumber(a), tonumber(b)
    if d.id ~= id or d.feita and a < b then -- missao nova, ou a mesma recomecou em outro dia
      cfg.diaria = { id = id, bichos = bichos }
      d = cfg.diaria
      d.premio = (t:match("[Rr]ecompensas?:%s*(.*)$") or ""):sub(1, 200)
      d.coins = tonumber(d.premio:lower():match("(%d+)%s*boss coin"))
      anota("MISSAO: " .. table.concat(bichos, ", ") .. " " .. a .. "/" .. b .. ". Premio: " .. d.premio)
    end
    d.feito, d.total, d.em, d.oficial, d.duvida = a, b, hora(), a, nil
    if a >= b then return fechar("o servidor mostrou " .. a .. "/" .. b) end
    return saveConfig()
  end
  local nome, na, nb = t:match("%(([^)]+)%)%s*:?%s*(%d+)%s*/%s*(%d+)") -- a cada bicho: "[...] Task (midnight asura): 12 / 10000"
  if nome and tonumber(nb) ~= d.total and not aberta() then -- ainda nao vi a linha do login, mas ja sei um dos bichos
    cfg.diaria = { id = "?" .. nome:lower() .. ":" .. nb, bichos = { nome:lower() }, total = tonumber(nb) }
    d = cfg.diaria
    anota("MISSAO pelo aviso da kill: " .. nome .. " " .. na .. "/" .. nb)
  end
  a, b = t:match("(%d+)%s*/%s*(%d+)")
  if a and d.total and tonumber(b) == d.total then
    d.feito, d.em, d.oficial, d.duvida = tonumber(a), hora(), tonumber(a), nil
    if d.feito >= d.total then fechar("o servidor mostrou " .. a .. "/" .. b) end
    return
  end
  if aberta() and not l:find("n[a\227]o ") and not l:find("ainda") and not l:find("falta") and (l:find("complet") or l:find("conclu") or l:find("finaliz") or l:find("parab")) then fechar(t:sub(1, 120)) end
end
onTalk(function(nome, _, _, t) if nome == "" or tostring(nome):lower():find("task", 1, true) then Pala.diariaLer(t) end end) -- so o servidor: outro player escrevendo a mesma frase nao vale
onTextMessage(function(_, t) Pala.diariaLer(t) end)

-- a linha sai na hora do login, antes de o bot carregar: le o que ja esta escrito no chat
local function lerChat()
  local K = modules.game_console
  local bar = K and K.consoleTabBar
  if not bar then return end
  local achei, abas, linhas = nil, bar.getTabs and bar:getTabs() or bar.tabs or {}, 0
  for _, aba in pairs(abas) do
    local p = bar:getTabPanel(aba)
    local buf = p and p:getChildById("consoleBuffer")
    for _, w in ipairs(buf and buf:getChildren() or {}) do
      local t = w:getText()
      linhas = linhas + 1
      if type(t) == "string" and t:find("Task: ?%[Daily Task%].*atual:") then achei = t end
    end
  end
  if achei then Pala.diariaLer(achei) end
  if not achei and not Pala.diariaChat and linhas > 0 then Pala.diariaChat = true anota("chat lido: " .. linhas .. " linhas, sem a missao") end
  return achei ~= nil
end
Pala.diariaLerChat = function() local ok, r = pcall(lerChat) if not ok and not Pala.diariaChat then Pala.diariaChat = true anota("chat: " .. tostring(r):sub(1, 150)) end return ok and r end
for _, ms in ipairs({ 1500, 6000, 20000 }) do schedule(ms, Pala.diariaLerChat) end

-- entre um login e outro o servidor pode nao dizer o progresso: conto os bichos daqui. So serve para mostrar, e para nao ficar la para sempre se o aviso do fim escapar
local kAntes
macro(5000, function()
  local d = aberta()
  local k = 0
  for _, b in ipairs(d and d.bichos or {}) do k = k + (tonumber((Pala.killsPor or {})[b]) or 0) end
  if not Pala.killsPor then return end
  local n = kAntes and k - kAntes or 0
  kAntes = k
  if not d or n <= 0 or n > 500 then return end
  d.feito = (tonumber(d.feito) or 0) + n
  if d.feito > d.total * 1.5 then
    if not d.duvida then d.duvida = true anota("ja matei bem mais que " .. d.total .. " e o servidor nao avisou nada: volto as hunts normais ate ele falar da missao de novo") saveConfig() end
  end
end)

-- para o arquivo dos chars e para a janela dos bosses
function Pala.diariaEstado()
  local d = D()
  if type(d.bichos) ~= "table" or hora() - (tonumber(d.em) or 0) > VALE then return end
  return { b = d.bichos, f = math.floor(math.min(d.feito or 0, d.total or 0)), t = d.total, ok = d.feita or nil, em = d.em, c = d.coins, du = d.duvida }
end
-- a hunt que serve para mais chars da nave ao mesmo tempo. nil = ninguem tem missao aberta, ou nao conheco hunt com esses bichos
local escolha, escolhaEm = nil, -1e9
function Pala.diariaHunt()
  if not cfg.diariaOn or Pala.naveMC() then return end
  if now - escolhaEm < 5000 then return escolha end
  escolhaEm, escolha = now, nil
  local todas = { Pala.diariaEstado() }
  if Pala.bossDosOutros then for _, s in ipairs(Pala.bossDosOutros(true)) do if type(s.d) == "table" then todas[#todas + 1] = s.d end end end
  local nota, max = {}, 0
  for _, d in ipairs(todas) do
    if not d.ok and not d.du and type(d.b) == "table" and (tonumber(d.f) or 0) < (tonumber(d.t) or 0) then
      for hunt, k in pairs(Pala.taskHuntsDe and Pala.taskHuntsDe(d.b) or {}) do
        nota[hunt] = (nota[hunt] or 0) + k
      end
    end
  end
  for hunt, n in pairs(nota) do if n > max and cfg.rotas[hunt] and Pala.podeHunt(hunt) then max, escolha = n, hunt end end
  return escolha
end
