-- ATUALIZACAO SOZINHA: a versao nova sai em uma pagina publica do GitHub e cada PC pega so os arquivos que mudaram.
-- Nada seu sai daqui: isto so LE. Nunca mexe em chars, nave nem remoto (configuracao, historico, nicks).
-- Confere tamanho e soma de cada arquivo e se o Lua abre, e so grava quando TUDO chegou certo. Depois pede o carregamento de sempre (em PZ).
local URL = "https://raw.githubusercontent.com/DevLeonan/odin-primot/main/"
local BASE = "/bot/" .. modules.game_bot.contentsPanel.config:getCurrentOption().text .. "/"
local TRAVA = BASE .. "nave/atualizando.json"
local PASTAS = { odin = true, vBot = true, cavebot = true, targetbot = true, cavebot_configs = true, targetbot_configs = true }
if cfg.autoAtualizar == nil then cfg.autoAtualizar = true end
local carregou, conferiu, passo, situacao = now, -1e9, nil, "versao " .. tostring(OdinVersao)
local function anota(t) situacao = t Pala.arquivo("atualizar.txt", t) end
local function ler(a)
  local ok, t = pcall(function() return g_resources.fileExists(BASE .. a) and g_resources.readFileContents(BASE .. a) end)
  return ok and type(t) == "string" and t or nil
end
local function soma(s) -- adler32
  local a, b, i, n = 1, 0, 1, #s
  while i <= n do
    local t = { s:byte(i, math.min(i + 255, n)) }
    for k = 1, #t do a = a + t[k] b = b + a end
    a, b, i = a % 65521, b % 65521, i + 256
  end
  return b * 65536 + a
end
Pala.somaTexto = soma
local function noDisco() return tonumber((ler("_Loader.lua") or ""):match("OdinN = (%d+)")) or 0 end
-- caminho valido: so as pastas do bot, sem voltar pasta
local function vale(p)
  if type(p) ~= "string" or p:find("%.%.") or p:find("[^%w_%-%./ ]") then return false end
  if p == "_Loader.lua" then return true end
  local pasta, ext = p:match("^([%w_]+)/.+%.(%a+)$")
  return PASTAS[pasta] == true and (ext == "lua" or ext == "otui" or ext == "ui" or ext == "cfg" or ext == "json")
end
local function http() return HTTP or modules.corelib and modules.corelib.HTTP end
-- o client nunca apaga uma consulta respondida: cada uma segurava na memoria o bot inteiro daquele carregamento (29/12: 12 copias presas)
pcall(function()
  local ops, apagar = http().operations, {}
  for id, o in pairs(ops) do if type(o) == "table" and type(o.url) == "string" and o.url:sub(1, #URL) == URL then apagar[#apagar + 1] = id end end
  for _, id in ipairs(apagar) do ops[id] = nil end
end)
local function pegar(caminho, volta)
  local H = http()
  if not H or not H.get then return volta(nil, "este client nao tem HTTP") end
  local op -- o client guarda a consulta para sempre, e com ela o bot inteiro deste carregamento: apago assim que responde
  local ok, e = pcall(function()
    op = H.get(URL .. caminho:gsub(" ", "%%20"), function(d, erro)
      if op and type(H.operations) == "table" then H.operations[op] = nil end
      volta(type(d) == "string" and d or nil, erro)
    end)
  end)
  if not ok then volta(nil, tostring(e)) end
end
local function parar(t) passo = nil if t then anota(t) end end
local function lua(p, texto) -- o arquivo abre?
  if not p:find("%.lua$") then return true end
  local f = loadstring or load
  if not f then return true end
  local ok, r = pcall(f, texto)
  return not ok or r ~= nil
end
local function gravar(p)
  local ultimo
  for _, a in ipairs(p.novos) do if a.nome == "_Loader.lua" then ultimo = a else g_resources.writeFileContents(BASE .. a.nome, a.texto) end end
  for _, a in ipairs(p.novos) do if a ~= ultimo and ler(a.nome) ~= a.texto then return parar("nao consegui gravar " .. a.nome .. ": tento de novo depois") end end
  if ultimo then g_resources.writeFileContents(BASE .. "_Loader.lua", ultimo.texto) end -- por ultimo: so agora a versao mudou de verdade
  parar("versao " .. p.m.versao .. " baixada (" .. #p.novos .. " arquivos): carrego assim que der")
  Pala.aviso("ODIN " .. p.m.versao .. " baixado. Carrego sozinho, em PZ.", "ok")
  pcall(function() g_resources.writeFileContents(BASE .. "remoto/ordem.json", json.encode({ id = os.time() .. "_atualizar", acao = "reload" })) end) -- todos os chars deste PC
end
local function conferir(manual)
  conferiu = now
  passo = { fase = "lista", t = now }
  local meu = passo
  pegar("manifest.json?" .. os.time(), function(d, erro)
    if passo ~= meu then return end
    local ok, m = pcall(function() return json.decode(d) end)
    if not d or not ok or type(m) ~= "table" or type(m.arquivos) ~= "table" or not tonumber(m.n) then
      return parar(manual and "nao consegui ver a versao nova" .. (erro and ": " .. tostring(erro) or "") or nil)
    end
    if m.n <= math.max(tonumber(OdinN) or 0, noDisco()) then
      if manual then Pala.aviso("Ja esta na ultima versao (" .. tostring(OdinVersao) .. ").", "ok") end
      return parar(manual and "ja esta na ultima versao" or nil)
    end
    for _, a in ipairs(m.arquivos) do if not vale(a[1]) then return parar("lista de arquivos estranha: nao atualizo") end end
    anota("versao nova: " .. tostring(m.versao) .. ", conferindo os arquivos")
    pcall(function() g_resources.writeFileContents(TRAVA, json.encode({ de = player:getName(), t = os.time() })) end)
    passo = { fase = "comparar", m = m, i = 1, falta = {}, novos = {}, t = now }
  end)
end
macro(100, function()
  local p = passo
  if not p then return end
  if now - p.t > 60000 then return parar("a internet demorou: tento de novo depois") end
  if p.fase == "comparar" then -- um arquivo por vez, para nao engasgar o jogo
    local a = p.m.arquivos[p.i]
    if not a then
      if #p.falta == 0 then return parar("os arquivos ja sao os mesmos") end
      p.fase, p.i, p.t = "baixar", 1, now
      return
    end
    local meu = ler(a[1])
    if not meu or #meu ~= a[2] or soma(meu) ~= a[3] then p.falta[#p.falta + 1] = a end
    p.i, p.t = p.i + 1, now
  elseif p.fase == "baixar" and not p.esperando then
    local a = p.falta[p.i]
    if not a then return gravar(p) end
    p.esperando = true
    pegar(a[1], function(d, erro)
      if passo ~= p then return end
      p.esperando = false
      if not d or #d ~= a[2] or soma(d) ~= a[3] then return parar(a[1] .. " nao chegou certo" .. (erro and " (" .. tostring(erro) .. ")" or "") .. ": tento de novo depois") end
      if not lua(a[1], d) then return parar(a[1] .. " veio com erro: nao atualizo") end
      p.novos[#p.novos + 1] = { nome = a[1], texto = d }
      p.i, p.t = p.i + 1, now
    end)
  end
end)
-- quem confere e o lider (ou quem joga sozinho), a cada 10 min. Um char por PC
local atrasado
macro(5000, function()
  if passo or now - carregou < 45000 then return end
  if noDisco() > (tonumber(OdinN) or 0) then -- outro char ja baixou: so falta carregar
    atrasado = atrasado or now
    if now - atrasado > 180000 and not Pala.recarregando then atrasado = now Pala.recarregarSeguro(true) end
    return
  end
  atrasado = nil
  if not cfg.autoAtualizar or Pala.naveMC() or now - conferiu < 600000 then return end
  local ok, t = pcall(function() return json.decode(g_resources.readFileContents(TRAVA)) end)
  if ok and type(t) == "table" and t.de ~= player:getName() and os.time() - (tonumber(t.t) or 0) < 300 then return end
  conferir(false)
end)
function Pala.atualizarAgora() if passo then return Pala.aviso("Ja estou conferindo.") end conferir(true) end
function Pala.atualizarSituacao() return situacao end

Pala.usarAba("Main")
Pala.titulo("Atualizacao")
Pala.switch("autoAtualizar", "Atualizar sozinho", "A cada 10 minutos ve se saiu versao nova do ODIN, baixa e carrega sozinho em PZ. Suas configuracoes nao mudam")
Pala.botao("PROCURAR VERSAO NOVA", Pala.atualizarAgora)
