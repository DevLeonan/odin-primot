-- SOCORRO ENTRE COMPUTADORES, so pelo nick. Quantos PCs voce quiser: o seu, o notebook, os amigos.
-- Os dois lados cadastram um char do outro. De tempos em tempos os clients se apresentam por mensagem privada:
--   "odin V lider;nome:voc:lvl:mw:pa,..."   quem somos
--   "odin X pk;x,y,z;x,y,z;vida;hunt"       estamos em PvP (qualquer motivo): venham.   "odin X -" acabou.   "odin X +pk" ele morreu
-- ALVO MARCADO: o PK bate, foge e volta em 2 ou 3 min. Ir embora assim que a briga para era chegar sempre atrasado. Quem ajuda fica de guarda na
-- PZ da entrada da hunt atacada ate ele morrer ou passar socorroGuarda min sem aparecer; cada golpe novo recomeca a conta
-- Quem recebe larga a hunt, passa no templo (ali desfaz a party), corre ate a briga sem parar em bicho e ja vira no alvo. Perto, entra na party
-- de quem chamou. Acabou, sai dela, refaz a sua e volta para a propria hunt. Cada nave continua com o proprio lider e as proprias regras.
local EU = player:getName()
local BASE = "/bot/" .. modules.game_bot.contentsPanel.config:getCurrentOption().text .. "/nave/"
local ARQ_L, ARQ_X = BASE .. "socorro_ligados.json", BASE .. "socorro_chamado.json"
if cfg.socorroNick == nil then cfg.socorroNick = true end
if cfg.ajudarSempre == nil then cfg.ajudarSempre = true end
if type(cfg.socorroGuarda) ~= "number" then cfg.socorroGuarda = 5 end
-- VOCE ABRIU PK (bateu primeiro, na mao, ou CACAR PLAYER ja perto dele): chama todos. Com "Abrir PK junto" ligado neste PC, os chars daqui vao mesmo com o
-- limite de mortes e batem no alvo ainda que ele esteja sem caveira. Desligado: vao, mas so batem em quem tem caveira.
-- TODO PvP de quem esta ligado e atendido, na hora: cacando, parado no templo ou no meio de uma caca. So nao vai quem esta morto, brigando,
-- com o player em IGNORAR, ou quando VOCE mexeu: PARAR TUDO (5 min) ou andar com as teclas no meio da ida (2 min)
local function perto(a, b) return a and b and a.z == b.z and getDistanceBetween(a, b) or 999 end
local function p3(s) local x, y, z = s:match("^(%d+),(%d+),(%d+)$") return x and { x = tonumber(x), y = tonumber(y), z = tonumber(z) } or nil end
local function q3(p) return p.x .. "," .. p.y .. "," .. p.z end
local function anota(t) Pala.arquivo("reforco.txt", "socorro: " .. t) end
local function lerArq(a)
  local ok, t = pcall(function() return g_resources.fileExists(a) and json.decode(g_resources.readFileContents(a)) end)
  return ok and type(t) == "table" and t or nil
end
local function gravarArq(a, t) pcall(function() g_resources.writeFileContents(a, json.encode(t)) end) end
local carreguei = now

-- ---------------------------------------------------------------- quem sou eu
local function minhaNave() -- { nomes } so deste PC, o lider primeiro
  local G, l = Pala.naveGrupo(), {}
  if G.on and Pala.naveOn() and Pala.meuChar(G.lider) then
    l[1] = G.lider
    for _, x in ipairs(G.membros or {}) do if x ~= G.lider and Pala.meuChar(x) then l[#l + 1] = x end end
  else l[1] = EU end
  return l
end
-- CADA UM NA SUA: na briga cada char fala por si, mas para os outros PCs a ficha continua sendo uma so, com todos os meus que estao no jogo
local function minhaFicha()
  if not Pala.naveSolo() then return minhaNave() end
  local l = {}
  for _, s in ipairs(Pala.naveTodos()) do if s.nome == EU or Pala.naveOnline(s.nome) then l[#l + 1] = s.nome end end
  return l
end
local function chefe() return minhaFicha()[1] == EU end

-- ---------------------------------------------------------------- ligados: nick que eu cadastrei -> { lider, l = { {n,v,l,m,p} }, hora }
-- Fica em arquivo: vale para todos os chars deste PC e continua valendo depois de recarregar
local LIG, ligEm, ligTexto = {}, -1e9, nil
local function ligados()
  if now - ligEm > 1500 then
    ligEm = now
    local t = lerArq(ARQ_L)
    if t then LIG = t end
  end
  return LIG
end
local function valido(quem, a, s) return type(a) == "table" and type(a.l) == "table" and Pala.ehAmigo(quem) and os.time() - (tonumber(a.hora) or 0) < (s or 1200) end
function Pala.socorroTem(nome) -- char de um PC ligado: nunca e inimigo
  if type(nome) ~= "string" then return false end
  for quem, a in pairs(ligados()) do if valido(quem, a, 57600) then for _, x in ipairs(a.l) do if x.n == nome then return true end end end end
  return false
end
function Pala.socorroTexto()
  if not cfg.socorroNick then return "Socorro pelo nick: desligado" end
  local am = Pala.listaDe("amigos")
  if #am == 0 then return "Socorro entre PCs: cadastre um\nnick de cada PC aqui embaixo" end
  local on, visto, falta = {}, {}, {}
  for quem, a in pairs(ligados()) do if valido(quem, a) and not visto[a.lider] then visto[a.lider] = true on[#on + 1] = a.lider end end
  table.sort(on)
  for _, n in ipairs(am) do if not valido(n, ligados()[n]) and not Pala.socorroTem(n) then falta[#falta + 1] = n end end
  if #on == 0 then return "Procurando " .. falta[1] .. "\n(ele cadastrou um char seu?)" end
  return "SOCORRO LIGADO\ncom " .. table.concat(on, ", ")
end

-- ---------------------------------------------------------------- apresentacao
local disse, tent = {}, {}
local fora, chameiEm = {}, {} -- lider que esta fora do jogo -> quando soube; lider -> ultimo chamado
local function ficha()
  local por = { [EU] = { voc = cfg.voc, lvl = lvl(), mw = itemAmount(3180), pa = itemAmount(3165) } }
  for _, s in ipairs(Pala.meusChars()) do
    local v = Pala.naveVivo(s.nome)
    local r = v and v.cerco and v.cerco.r or {}
    por[s.nome] = { voc = s.voc, lvl = s.lvl, mw = r.mw, pa = r.pa }
  end
  local l, t = minhaFicha(), {}
  for i, x in ipairs(l) do
    local s = por[x] or {}
    if i <= 7 then t[#t + 1] = x .. ":" .. (s.voc or "EK") .. ":" .. math.floor(tonumber(s.lvl) or 1) .. ":" .. ((tonumber(s.mw) or 0) > 0 and 1 or 0) .. ":" .. ((tonumber(s.pa) or 0) > 0 and 1 or 0) end
  end
  return l[1] .. ";" .. table.concat(t, ",")
end
onTextMessage(function(_, t) -- fora do jogo: nao fica chamando
  if not t:lower():find("not online") then return end
  -- a mensagem nao diz quem: so marca "fora" com um unico chamado no ar, sem apresentacao junto, e nunca quem deu noticia ha pouco
  local um, n, outra = nil, 0, false
  for k, em in pairs(chameiEm) do if now - em < 6000 then um, n = k, n + 1 end end
  for _, em in pairs(disse) do if now - em < 8000 and now >= em then outra = true end end
  if n == 1 and not outra and not Pala.socorroFresco(um) then fora[um] = now end
  for k, em in pairs(disse) do if now - em < 4000 then disse[k], tent[k] = now + 200000, 0 end end
end)
local listaAntes
macro(3000, function()
  if not cfg.socorroNick or not cfg.amigos or now - carreguei < 15000 or hppercent() <= 0 then return end
  local sou = chefe()
  local t = table.concat(minhaFicha(), ",")
  if listaAntes and t ~= listaAntes then for k in pairs(disse) do disse[k] = math.min(disse[k], now - 400000) end end -- mudou quem esta na nave: conta logo
  listaAntes = t
  for _, n in ipairs(Pala.listaDe("amigos")) do
    if not Pala.meuChar(n) then
      local k = n:lower()
      local ok = valido(n, ligados()[n], 900)
      local cada = ok and 420000 or (tent[k] or 0) < 4 and 40000 or 120000
      if not sou then cada = ok and 1e9 or cada * 2 end -- o amigo pode ter cadastrado um MC meu: ele tambem se apresenta, mais devagar
      if now - (disse[k] or -1e9) >= cada then
        disse[k], tent[k] = now, (tent[k] or 0) + 1
        Pala.partyMandar("V", ficha(), { para = n, sempre = true, ttl = 20000 })
        return -- uma por vez
      end
    end
  end
end)
-- na hora da briga vale quem ja foi ligado hoje, mesmo sem noticia ha mais de 20 min: as 22:44 um PC tinha acabado de entrar, ninguem contava com ele, e o
-- chamado nao saiu. Se ele estiver fora do jogo o servidor responde na hora, e ai espero 1 min para tentar de novo
function Pala.socorroFresco(lider) for quem, a in pairs(ligados()) do if a.lider == lider and valido(quem, a) then return true end end return false end
function Pala.socorroChamaveis()
  local l, ja, u = {}, {}, {}
  if cfg.socorroNick then for quem, a in pairs(ligados()) do if valido(quem, a, 57600) then l[#l + 1] = { quem = quem, lider = a.lider, hora = tonumber(a.hora) or 0, l = a.l } end end end
  table.sort(l, function(a, b) if a.hora ~= b.hora then return a.hora > b.hora end return a.quem < b.quem end) -- o mais novo de cada PC
  for _, x in ipairs(l) do
    local meuPc = false -- mudou de lider: a ficha velha ainda fala dos mesmos chars
    for _, y in ipairs(x.l) do meuPc = meuPc or ja[y.n] == true end
    if not meuPc and now - (fora[x.lider] or -1e9) > 60000 then u[#u + 1] = x.lider for _, y in ipairs(x.l) do ja[y.n] = true end end
  end
  return u
end
function Pala.socorroLideres() -- um nome por PC ligado
  local l, ja = {}, {}
  if cfg.socorroNick then for quem, a in pairs(ligados()) do if valido(quem, a) and not ja[a.lider] then ja[a.lider] = true l[#l + 1] = a.lider end end end
  return l
end
-- mostra os chars dos outros PCs na aba PARTY
macro(20000, function()
  for quem, a in pairs(ligados()) do
    if valido(quem, a) and Pala.redeNovo then
      for _, x in ipairs(a.l) do local e = Pala.redeNovo(x.n) e.voc, e.lvl, e.mw, e.pa, e.odin, e.ouviO = x.v, x.l, x.m, x.p, true, now end
    end
  end
end)

-- ---------------------------------------------------------------- ouvir
local FRESCO = 35000 -- a briga so acaba quando avisam (ou 35 s sem noticia): uma mensagem perdida nao pode mandar ninguem embora
local function mesmaNave(a, b)
  if a == b then return true end
  for quem, x in pairs(ligados()) do
    if valido(quem, x, 57600) then
      local ta, tb = false, false
      for _, y in ipairs(x.l) do ta, tb = ta or y.n == a, tb or y.n == b end
      if ta and tb then return true end
    end
  end
  return false
end
local evito -- { pk, hunt, de, t }: onde esta o player que passou do limite de mortes (limite.lua)
local disseVersao = {}
local chamado, chamadoId = nil, nil -- { de, pk, pos, alvo, hp, hunt, t, fim }
local function receberFicha(nome, s)
  local lider, resto = s:match("^([^;]+);(.+)$")
  if not lider or #s > 260 then return end
  local l, temQuem, temLider = {}, false, false
  for x in resto:gmatch("[^,]+") do
    local n, v, nv, m, p = x:match("^(%a[%a%s'%-%.]*):(%u%u):(%d+):([01]):([01])$")
    if not n or #n > 30 or Pala.meuChar(n) or #l >= 7 then return end
    l[#l + 1] = { n = n, v = v, l = tonumber(nv), m = tonumber(m), p = tonumber(p) }
    temQuem, temLider = temQuem or n == nome, temLider or n == lider
  end
  if not temQuem or not temLider then return end
  ligEm = -1e9
  local t = ligados()
  local novo = not valido(nome, t[nome])
  for k, a in pairs(t) do if not valido(k, a, 57600) then t[k] = nil end end
  t[nome] = { lider = lider, l = l, hora = os.time() }
  gravarArq(ARQ_L, t)
  if not disseVersao[nome] and OdinN then disseVersao[nome] = true Pala.partyMandar("X", "!versao;ODIN;" .. OdinN, { para = nome, ttl = 30000, sempre = true }) end -- para saber daqui se o outro PC atualizou
  if novo then
    disse[nome:lower()] = math.min(disse[nome:lower()] or -1e9, now - 1e6) -- acabei de ouvir: ja me apresento tambem
    Pala.aviso("SOCORRO LIGADO com a nave de " .. lider .. ".", "ok")
    if chefe() then Pala.colaContar(lider) end -- quem acabou de ligar fica no mesmo modo: vale o clique mais novo dos dois
    anota("ligado com " .. lider .. " (" .. #l .. " chars), pelo nick " .. nome)
  end
end
-- quem foi chamado responde: "vou" ou por que nao vai. Sem isso parecia que o outro PC estava quebrado
local MOTIVO = { vou = "esta indo ajudar", limite = "nao vai: ja morreu demais para ele", tregua = "nao vai agora: esperando depois de morrer demais", ignorado = "nao vai: ele esta em IGNORAR la",
  parado = "nao vai: apertaram PARAR TUDO la", teclas = "nao vai: estao andando na mao la", brigando = "nao vai agora: tambem esta em PvP", rota = "nao vai: nao sabe o caminho", desligado = "nao vai", quest = "nao vai: esta em modo quest",
  morto = "nao vai agora: acabou de morrer", vida = "nao vai agora: esta com pouca vida", stamina = "nao vai agora: comprando stamina", outro = "nao vai agora: ja esta ajudando outro PC" }
local respondi = {}
local function responder(de, pk, m, min)
  if type(de) == "string" and Pala.meuChar(de) then return end -- char meu, neste PC: nao precisa de mensagem
  if not chefe() or type(de) ~= "string" then return end
  local k = de .. pk .. m
  if now - (respondi[k] or -1e9) < 60000 then return end
  respondi[k] = now
  Pala.partyMandar("X", "!" .. m .. ";" .. pk .. ";" .. math.max(0, math.ceil(min or 0)), { para = de, ttl = 20000, urgente = true, sempre = true })
end
local function receberResposta(nome, s)
  local m, pk, min = s:match("^!(%a+);([^;]+);(%d+)$")
  if m == "versao" then return anota(nome .. " esta no ODIN " .. min) end
  if not m or not MOTIVO[m] or #pk > 40 then return end
  local t = nome .. " " .. MOTIVO[m] .. (tonumber(min) > 0 and " (mais " .. min .. " min)" or "")
  anota("resposta: " .. t .. " [" .. pk .. "]")
  Pala.aviso(t .. ".", m == "vou" and "ok" or "perigo")
end
local function receberChamado(nome, s)
  if s == "-" then if chamado and mesmaNave(chamado.de, nome) then chamado.fim = true end return end
  if evito and s == "+" .. evito.pk then evito = nil end
  if s:sub(1, 1) == "+" then if chamado and chamado.pk == s:sub(2) then chamado.fim, chamado.morto = true, true end return end
  local pk, a, b, hp, h = s:match("^([^;]+);([%d,]+);([%d,]+);(%d+);(.+)$")
  a, b = a and p3(a), b and p3(b)
  if not a or not b or #pk > 40 or Pala.meuChar(pk) or Pala.protegido(pk) then return end
  local marca = h:match(";([!?])$") -- ! = voce abriu PK   ? = cacando ele, mas so bate com caveira
  if marca then h = h:sub(1, -3) end
  local abriram = marca ~= nil and cfg.abrirJunto == true
  local manda = abriram -- so quando voce abriu PK a lista de 1 hora nao segura (limite.lua)
  if not cfg.rotas[h] then h = Pala.huntPerto(a) end
  if not manda and Pala.limiteBloqueado(pk) then
    responder(nome, pk, "limite", Pala.limiteFalta(pk))
    evito = { pk = pk, hunt = h, de = nome, t = now } return
  end -- ja matou demais: por 1 h nao vou atras dele
  local la = not manda and Pala.limiteOnde(h)
  if la then -- o chamado e contra outro, mas quem esta na lista acabou de me matar nessa hunt
    responder(nome, la, "limite", Pala.limiteFalta(la))
    evito = { pk = la, hunt = h, de = nome, t = now } return
  end
  if chamado and not chamado.fim and now - chamado.t < FRESCO and not mesmaNave(chamado.de, nome) then
    if chamado.pk ~= pk then responder(nome, pk, "outro") end
    return
  end -- ja estou indo ajudar outro PC: um de cada vez
  chamado = { de = nome, pk = pk, pos = a, alvo = b, hp = tonumber(hp), hunt = h, t = now, manda = manda or nil, abri = abriram and marca == "!" or nil }
end
function Pala.socorroOuvir(tipo, nome, s)
  if not cfg.socorroNick or Pala.meuChar(nome) then return end
  if tipo == "V" then if Pala.ehAmigo(nome) then receberFicha(nome, s) end return end -- so de quem EU cadastrei
  if not Pala.ehAmigo(nome) and not Pala.socorroTem(nome) then return end
  if s:sub(1, 1) == "!" then return receberResposta(nome, s) end
  receberChamado(nome, s)
  gravarArq(ARQ_X, { de = nome, m = s, hora = os.time(), id = os.time() .. "_" .. math.random(1, 99999) }) -- a mensagem chega em um char so: conta para os outros daqui
end
macro(400, function()
  if not cfg.socorroNick then return end
  local t = lerArq(ARQ_X)
  if not t or t.id == chamadoId then return end
  chamadoId = t.id
  if os.time() - (tonumber(t.hora) or 0) <= 5 and type(t.m) == "string" and type(t.de) == "string" and (Pala.ehAmigo(t.de) or Pala.socorroTem(t.de)) then receberChamado(t.de, t.m) end
end)

-- CADA UM NA SUA: os chars deste PC chamam uns aos outros por arquivo, sem gastar mensagem do servidor
local function arqSolo(n) return BASE .. "solo_x_" .. n:gsub("[^%w]", "_") .. ".json" end
local soloVi, soloGravei = {}, -1e9
local function soloDizer(m, ja) -- m = a mesma mensagem que vai para os outros PCs
  if not Pala.naveSolo() or not ja and now - soloGravei < 1000 then return end
  soloGravei = now
  gravarArq(arqSolo(EU), { de = EU, m = m, hora = os.time(), id = os.time() .. "_" .. math.random(1, 99999) })
end
macro(400, function()
  if not cfg.socorroNick or not Pala.naveSolo() then return end
  for _, s in ipairs(Pala.meusChars()) do
    local t = s.nome ~= EU and lerArq(arqSolo(s.nome))
    if t and t.id ~= soloVi[s.nome] then
      soloVi[s.nome] = t.id
      if os.time() - (tonumber(t.hora) or 0) <= 5 and type(t.m) == "string" and t.de == s.nome then receberChamado(t.de, t.m) end
    end
  end
end)

-- ---------------------------------------------------------------- chamar: qualquer PvP ativo na minha nave
local semRota = -1e9
local function huntDaBriga(onde) -- a hunt da nave, se a briga e nela; se fui pego no caminho ou cacando alguem, a hunt de onde a briga esta
  local n = Pala.naveHunt(minhaNave()[1])
  local t = n and cfg.rotas[n]
  local u = type(t) == "table" and t[#t]
  if u and math.max(math.abs((u.nx or u.x) - onde.x), math.abs((u.ny or u.y) - onde.y)) <= 200 then return n end
  return Pala.huntPerto(onde) or n or "-"
end
local indo, acabouEm = nil, -1e9 -- indo = { de, pk, hunt, t, ult = ultima vez que ele apareceu }
local naMao, ultimoPk = -1e9, nil
local chamei, avisados = {}, false
local function pvpDaNave()
  local pk, onde, hp = Pala.pvpAtivo(), pos(), hppercent()
  local ab = Pala.abriPk()
  for _, x in ipairs(minhaNave()) do
    local s = x ~= EU and Pala.naveVivo(x) or {}
    local n = s.pvp
    if s.ab and Pala.meuChar(s.nome) then ab = ab or s.ab end
    if n and not s.pz and (s.hp or 0) > 0 and Pala.meuChar(s.nome) then if not pk then pk, onde = n, s.pos end hp = math.min(hp, s.hp) end
  end
  local marca = pk and ab == pk and "!" or nil
  if not pk or not marca then
    local n = not Pala.naveMC() and Pala.cacaNoLocal() or nil
    if n and (not pk or pk == n) then pk, onde, marca = n, pk and onde or pos(), cfg.cacaSemCaveira and "!" or "?" end
  end
  return pk, onde, hp, marca
end
-- morreu na nossa mao: avisa todo mundo, para ninguem ficar de guarda por um morto
local contei = {}
local function morreu(n)
  if type(n) ~= "string" or not cfg.socorroNick or now - (contei[n] or -1e9) < 15000 then return end
  if chamado and chamado.pk == n then chamado.fim, chamado.morto = true, true end
  if not avisados and not indo then return end
  contei[n] = now
  soloDizer("+" .. n, true)
  for quem, a in pairs(ligados()) do if (valido(quem, a) and indo or valido(quem, a, 57600) and chamei[a.lider]) then Pala.partyMandar("X", "+" .. n, { para = a.lider, urgente = true, sempre = true, ttl = 8000 }) end end
  chamei, avisados = {}, false
end
do
  local a, b = Pala.pkMorreu, Pala.abateu
  if a then Pala.pkMorreu = function(n, ...) morreu(n) return a(n, ...) end end
  if b then Pala.abateu = function(c, ...) local n = c and c:getName() local r = b(c, ...) morreu(n) return r end end
end
macro(500, function()
  if not cfg.socorroNick or hppercent() <= 0 then return end
  -- cada char vivo da nave avisa um PC diferente: chega na hora em todos e nenhum fala demais. Um calado pelo servidor passa a vez
  local fala, minha = {}, nil
  for _, x in ipairs(minhaNave()) do
    local s = x ~= EU and Pala.naveVivo(x)
    if x == EU and not Pala.caladoPeloServidor() or s and (s.hp or 0) > 0 and not s.mudo then fala[#fala + 1] = x if x == EU then minha = #fala end end
  end
  if not minha then return end
  local pk, onde, hp, marca = pvpDaNave()
  local L = Pala.naveMC() and Pala.naveLider()
  local dono = indo and indo.pk or L and type(L.soc) == "string" and type(L.caca) == "table" and L.caca.n or now - acabouEm < 25000 and ultimoPk or nil
  -- 29/12 10:36: o Jogado chamou e caiu. Os meus continuaram la contra os mesmos PKs e ninguem chamou mais ninguem: dois morreram sozinhos.
  -- Quem chamou calou (caiu, saiu) e eu ainda brigo: agora quem chama sou eu
  local calou = not chamado or chamado.fim or chamado.pk ~= pk or now - chamado.t > 15000
  if pk and pk == dono and not calou then return end -- fui eu que cheguei para ajudar: quem chama e a nave atacada. Outro player em cima de mim e briga nova, e eu chamo
  if not pk or Pala.protegido(pk) or not onde then
    if avisados and now - avisados > 9000 then
      if Pala.naveSolo() then -- CADA UM NA SUA: eu cai ou sai, mas outro char meu ainda briga: nao acabou
        for _, s in ipairs(Pala.meusChars()) do if s.nome ~= EU and s.pvp and not s.pz and (s.hp or 0) > 0 then return end end
      end
      avisados = false
      soloDizer("-", true)
      for lider in pairs(chamei) do Pala.partyMandar("X", "-", { para = lider, ttl = 8000 }) end
      chamei = {}
    end
    return
  end
  local c = getPlayerByName(pk)
  local v = Pala.pkVisto and Pala.pkVisto() or nil
  local q = c and c:getPosition() or v and v.nome == pk and v.idade < 8000 and v or onde
  avisados = now
  local h = huntDaBriga(onde)
  soloDizer(pk .. ";" .. q3(onde) .. ";" .. math.floor(q.x) .. "," .. math.floor(q.y) .. "," .. q.z .. ";" .. math.floor(hp) .. ";" .. h .. (marca and ";" .. marca or ""))
  local paraQuem = {}
  for _, l in ipairs(Pala.socorroChamaveis()) do if not Pala.redePlanoTem(l) then paraQuem[#paraQuem + 1] = l end end
  table.sort(paraQuem)
  local meus = 0
  for i = 1, #paraQuem do if (i - 1) % #fala + 1 == minha then meus = meus + 1 end end
  for i, l in ipairs(paraQuem) do
    local a = { lider = l }
    if (i - 1) % #fala + 1 == minha and now - (chamei[l] or -1e9) > math.max(9000, meus * 4500) then
      if not chamei[a.lider] then anota("chamei " .. a.lider .. ": " .. pk .. " em " .. tostring(h) .. (marca and " (voce abriu)" or "")) end
      chamei[a.lider] = now
      chameiEm[a.lider] = now
      Pala.partyMandar("X", pk .. ";" .. q3(onde) .. ";" .. math.floor(q.x) .. "," .. math.floor(q.y) .. "," .. q.z .. ";" .. math.floor(hp) .. ";" .. h .. (marca and ";" .. marca or ""), { para = a.lider, urgente = true })
    end
  end
end)

-- ---------------------------------------------------------------- ir ajudar (o lider decide, a nave toda vai junto)
function Pala.socorroIndo() return indo ~= nil end
function Pala.socorroPista()
  if not indo or not chamado then return end
  if Pala.socorroPodeGuardar() and now - chamado.t > 12000 then return end -- ja fui la e a noticia e velha: ai quem procura e o exiva
  return chamado.alvo and now - chamado.t < 11000 and chamado.alvo or chamado.pos
end
local function acabou(motivo)
  anota("fim, ajudando " .. indo.de .. ": " .. motivo)
  ultimoPk, indo, acabouEm = indo.pk, nil, now
end
local semBriga
-- de guarda so com a briga ACABADA e depois de ter ido ate onde ela era: antes disso o lugar de quem ajuda e em cima do alvo
function Pala.socorroPodeGuardar()
  if not indo or not chamado then return true end
  if not chamado.fim and now - chamado.t < FRESCO then return false end
  return chamado.fim == true or indo.la == true or now - (indo.chegou or now) > 60000
end
function Pala.socorroViu() semBriga = now if indo then indo.ult = now end end -- vi ele da entrada: a marca recomeca
local function eleEsta(h) return evito ~= nil and h ~= nil and evito.hunt == h and now - evito.t < 60000 and Pala.limiteBloqueado(evito.pk) end
local function voltarPraCasa(motivo, texto)
  acabou(motivo)
  Pala.pararCaca(texto)
end
macro(300, function()
  if not cfg.socorroNick or Pala.naveMC() or Pala.questAtiva() then
    if indo == nil and chamado and now - chamado.t < 3000 and Pala.questAtiva() then responder(chamado.de, chamado.pk, "quest") end
    indo = nil
    return
  end
  local fresco = chamado and not chamado.fim and now - chamado.t < FRESCO
  if fresco and now - chamado.t < 3000 then -- quem chamou sempre fica sabendo: antes, em alguns casos, este PC ficava mudo
    if hppercent() <= 0 then responder(chamado.de, chamado.pk, "morto")
    elseif indo and indo.pk == chamado.pk then responder(chamado.de, chamado.pk, "vou")
    elseif not indo and Pala.comprandoStamina() then responder(chamado.de, chamado.pk, "stamina")
    elseif not indo and hppercent() < 35 then responder(chamado.de, chamado.pk, "vida") end
  end
  if indo then
    local c = cfg.caca
    if hppercent() <= 0 then return acabou("morri") end
    if type(c) ~= "table" or not c.reforco then if now - (Pala.parouCaveEm or -1e9) < 3000 then naMao = now end return acabou("a caca acabou") end -- so quando VOCE parou: mexer o mouse na hora em que o PK morria calava o socorro por 2 min
    if chamado and chamado.morto and chamado.pk == indo.pk and not Pala.pvpAtivo() then return voltarPraCasa(indo.pk .. " morreu", indo.pk .. " morreu, voltando para a nossa hunt") end
    if not c.manda and eleEsta(indo.hunt) then return voltarPraCasa(evito.pk .. " esta la e passou do limite de mortes", evito.pk .. " esta la: voltando para a nossa hunt") end
    if Pala.ignorado(indo.pk) then return voltarPraCasa("ignorado", "voltando para a nossa hunt") end
    if fresco and chamado.pk ~= indo.pk and not Pala.revidando() then indo.pk, c.nome, c.abri = chamado.pk, chamado.pk, nil end
    if fresco and chamado.pk == indo.pk and chamado.manda then c.manda, c.abri = true, c.abri or chamado.abri end
    if Pala.cacaRastreando() then
      indo.chegou = indo.chegou or now
      if chamado and chamado.pos.z == posz() and perto(pos(), chamado.pos) <= 10 then indo.la = true end
    end
    if fresco or Pala.pvpAtivo() then
      if semBriga then indo.la, indo.chegou = nil, nil end -- briga nova: vai ate ela de novo
      semBriga, indo.ult = nil, now
      if fresco then indo.de = chamado.de end
      if fresco and chamado.hunt and cfg.rotas[chamado.hunt] and chamado.hunt ~= indo.hunt and not Pala.revidando() and perto(pos(), chamado.pos) > 90 then -- a nave atacada mudou de hunt
        local volta, tinha = c.volta, c.tinha
        indo.hunt = chamado.hunt
        local manda, abriu = c.manda, c.abri
        if Pala.cacarReforco(indo.pk, indo.hunt, manda) then cfg.caca.abri = abriu cfg.caca.volta, cfg.caca.tinha, cfg.caca.soc, cfg.caca.ate = volta, tinha, true, os.time() + 86400 end
      elseif Pala.cacaGuardando() then Pala.cacaGuarda(false) end
      return
    end
    semBriga = semBriga or now
    local pk = indo.pk
    if now - indo.ult > cfg.socorroGuarda * 60000 then return voltarPraCasa(pk .. " nao voltou em " .. cfg.socorroGuarda .. " min", pk .. " nao voltou, de volta para a nossa hunt") end
    -- cheguei e a briga parou: procuro um pouco se ele ainda esta perto, senao guarda na entrada
    if now - semBriga > 6000 and Pala.cacaRastreando() and Pala.socorroPodeGuardar() and not Pala.revidando() and not (Pala.cacaPertoDele() and now - semBriga < 45000) then
      anota("de guarda na entrada de " .. tostring(indo.hunt) .. ": " .. pk .. " fugiu, espero ele voltar")
      Pala.cacaGuarda(true)
    end
    return
  end
  semBriga = nil
  if evito and now - evito.t < FRESCO and evito.hunt and cfg.rotas[evito.hunt] and evito.hunt ~= storage._configs.cavebot_configs.selected and (cfg.cheias[evito.hunt] or 0) < os.time() + 1800 then
    cfg.cheias[evito.hunt] = os.time() + 3600 -- a nossa proxima hunt nao pode ser onde ele esta
    anota("limite de mortes: nao vou ajudar " .. evito.de .. " contra " .. evito.pk .. ", e evito " .. evito.hunt)
  end
  local manda = fresco and chamado.manda or nil
  if fresco and now - chamado.t < 3000 and now - acabouEm > 3000 then
    if now - naMao < 120000 then responder(chamado.de, chamado.pk, "teclas", (120000 - now + naMao) / 60000)
    elseif now - (Pala.parouTudoEm or -1e9) < 300000 then responder(chamado.de, chamado.pk, "parado", (300000 - now + Pala.parouTudoEm) / 60000)
    elseif Pala.limiteTregua() and not manda then responder(chamado.de, chamado.pk, "tregua", (900 - os.time() + (tonumber(cfg.limite.tre) or 0)) / 60)
    elseif Pala.ignorado(chamado.pk) then responder(chamado.de, chamado.pk, "ignorado")
    elseif Pala.revidando() then responder(chamado.de, chamado.pk, "brigando") end
  end
  if not manda and (Pala.limiteTregua() or chamado and eleEsta(chamado.hunt)) then return end
  if not fresco or now - chamado.t > 20000 or now - acabouEm < 3000 or now - semRota < 10000 or now - naMao < 120000 or now - (Pala.parouTudoEm or -1e9) < 300000 then return end
  local tinhaCaca = type(cfg.caca) == "table" and cfg.caca or nil
  if hppercent() < 35 or tinhaCaca and tinhaCaca.reforco or Pala.revidando() or Pala.comprandoStamina() or Pala.ignorado(chamado.pk) or Pala.cofreSegura() then return end
  if not chamado.hunt or not cfg.rotas[chamado.hunt] then
    if perto(pos(), chamado.pos) > 90 then
      semRota = now -- tenta de novo em 10 s
      responder(chamado.de, chamado.pk, "rota")
      return anota("nao sei o caminho ate " .. chamado.de .. ", em " .. q3(chamado.pos))
    end
    chamado.hunt = Pala.huntAqui() or storage._configs.cavebot_configs.selected
  end
  if Pala.bossando() and not Pala.bossLargar("ajudar " .. chamado.de) then return end -- termina o boss que esta fazendo e vai
  if Pala.medindo() then Pala.medirParar("indo ajudar") end
  if not Pala.cacarReforco(chamado.pk, chamado.hunt, manda) then return end
  cfg.caca.abri = chamado.abri
  responder(chamado.de, chamado.pk, "vou")
  if tinhaCaca then cfg.caca.volta, cfg.caca.tinha = tinhaCaca.volta, tinhaCaca.tinha end -- larguei uma caca sua por isto: a hunt de casa continua a mesma
  cfg.caca.soc, cfg.caca.ate = true, os.time() + 86400
  indo = { de = chamado.de, pk = chamado.pk, hunt = chamado.hunt, t = now, ult = now }
  Pala.aviso("SOCORRO: indo ajudar " .. chamado.de .. " contra " .. chamado.pk .. "!", "perigo")
  anota("indo ajudar " .. chamado.de .. " contra " .. chamado.pk .. " em " .. chamado.hunt)
end)

-- ---------------------------------------------------------------- party so na hora da briga
-- de guarda cada nave fica na propria party: level diferente desliga a exp dividida de quem esta cacando
function Pala.socorroEstado() return indo and not Pala.cacaGuardando() and indo.de or nil end -- vai no arquivo da nave: os MCs ficam sabendo
local function quemAjudo()
  if indo then return Pala.socorroEstado() end
  local L = Pala.naveMC() and Pala.naveLider()
  return L and type(L.soc) == "string" and L.soc or nil
end
function Pala.socorroAjudando() return quemAjudo() ~= nil end
local function genteDe(nome)
  local l = {}
  if Pala.naveSolo() and (nome == nil or Pala.meuChar(nome)) then
    for _, s in ipairs(Pala.meusChars()) do if s.nome ~= EU then l[#l + 1] = s.nome end end
    if nome then return l end
  end
  for quem, a in pairs(ligados()) do
    if valido(quem, a, 57600) then
      local e = nome == nil or quem == nome
      for _, x in ipairs(a.l) do e = e or x.n == nome end
      if e then for _, x in ipairs(a.l) do l[#l + 1] = x.n end end
    end
  end
  return l
end
local pvpEm, entrei = -1e9, -1e9
macro(250, function()
  if not cfg.socorroNick or not cfg.naveParty or hppercent() <= 0 then return end
  local e = player:getShield()
  local membro, manda = e == 3 or e == 5 or e == 7 or e == 9, e == 4 or e == 6 or e == 8 or e == 10
  local de = quemAjudo()
  if de then
    if membro or manda then
      local junto = false
      for _, n in ipairs(genteDe(de)) do local c = getPlayerByName(n) if c and c:isPartyMember() then junto = true end end
      if junto then cfg.socParty = true return end
      if not isInFight() and (isInPz() or Pala.noTemplo()) and now - (Pala.saiuParty or -1e9) > 1500 then Pala.saiuParty = now g_game.partyLeave() end -- em luta o servidor nao deixa sair
      return
    end
    for _, n in ipairs(genteDe(de)) do
      local c = getPlayerByName(n)
      if c and c:getShield() == 1 then cfg.socParty, entrei = true, now return g_game.partyJoin(c:getId()) end
    end
    return
  end
  if pvpDaNave() then pvpEm = now end
  if Pala.naveSolo() and manda and now - pvpEm < 30000 then cfg.socParty = true end -- a party da briga fui eu que montei: ela tambem acaba com a briga
  if cfg.socParty and not membro and not manda and now - entrei > 5000 then cfg.socParty = nil end -- o servidor demora a mostrar o escudo: sem os 5 s eu esquecia que entrei e ficava na party do outro PC
  -- quem caca sozinho e entrou na party do outro: sai quando a briga acaba
  if cfg.socParty and (membro or manda and now - pvpEm > 15000) and not Pala.naveOn() and (not isInFight() or isInPz()) and now - (Pala.saiuParty or -1e9) > 3000 then Pala.saiuParty = now return g_game.partyLeave() end
  -- estou na briga: convida rapido todo mundo que veio ajudar
  if membro or now - pvpEm > 30000 or not Pala.naveSolo() and not chefe() then return end
  for _, n in ipairs(genteDe()) do
    local c = getPlayerByName(n)
    if c and c:getShield() == 0 and not c:isPartyMember() and now - (Pala.convidou or -1e9) > 300 then Pala.convidou = now return g_game.partyInvite(c:getId()) end
  end
end)
