-- REVIDE: alguem abriu PK em um char da nave? Todos viram nele: ataque, follow e magia forte.
-- So vale com as duas coisas juntas: ele bateu PRIMEIRO e esta com caveira branca, vermelha ou preta.
-- Atacar player com essas caveiras nao da caveira. Amarela: ele bateu em MIM enquanto eu estava com caveira (quem bate em caveira nao ganha uma).
-- So quem apanhou ve a amarela, e para esse e defesa: tambem nao da frag. Para os outros da nave ele aparece sem caveira, e esses nao batem
local CAVEIRA = { [3] = "branca", [4] = "vermelha", [5] = "preta" }
local foco -- alvo da nave
local briga = {} -- nome -> { quem = "ele" ou "eu", t = ultimo golpe, bateu = ultimo golpe dele }
local function bateuEmMim(nome) local b = briga[nome] return b ~= nil and b.bateu ~= nil and now - b.bateu < 60000 end
function Pala.comCaveira(c) return c ~= nil and (CAVEIRA[c:getSkull()] ~= nil or c:getSkull() == 1 and bateuEmMim(c:getName())) end
if not cfg.revideV2 then cfg.revideV2, cfg.revide = true, true end -- um clique sem querer no lider deixava a nave inteira sem reagir
-- na nave basta um dos chars estar com o revide ligado: apanhou um, vao todos
local function ligado()
  if cfg.revide then return true end
  if not Pala.naveOn() then return false end
  for _, s in ipairs(Pala.naveEstados()) do if s.rv then return true end end
  local L = Pala.naveMC() and Pala.naveLider()
  return L and L.rv == true or false
end

-- player de fora sem caveira na tela: magia de area nele daria red
function Pala.temInocente()
  for _, c in ipairs(getSpectators(false)) do
    if c:isPlayer() and not c:isLocalPlayer() and not Pala.aliado(c) and not CAVEIRA[c:getSkull()] then return true end
  end
  return false
end


-- ---------------------------------------------------------------- ignorar: a nave nao ataca nem persegue este player e segue a hunt.
-- Vale para todos os seus chars (arquivo nave/ignorar.json: nome -> ate quando). Cura, potion e defesa continuam normais
if type(cfg.ignorarMin) ~= "number" then cfg.ignorarMin = 60 end
local ARQ_IG = "/bot/" .. modules.game_bot.contentsPanel.config:getCurrentOption().text .. "/nave/ignorar.json"
local ignorados, igLido = {}, -1e9
local function lerIgnorados(ja)
  if not ja and now - igLido < 500 then return ignorados end
  igLido = now
  local ok, t = pcall(function() return g_resources.fileExists(ARQ_IG) and json.decode(g_resources.readFileContents(ARQ_IG)) or {} end)
  if ok and type(t) == "table" then ignorados = t end -- pegou o arquivo no meio da escrita: fica com o que ja sabia
  return ignorados
end
Pala.cobrar = {} -- nome minusculo -> ate quando voltar a bater
local function gravarIgnorados()
  igLido = now
  pcall(function() g_resources.writeFileContents(ARQ_IG, json.encode(ignorados)) end)
end
function Pala.ignorado(nome) return type(nome) == "string" and (tonumber(lerIgnorados()[nome:lower()]) or 0) > os.time() end
function Pala.ignoradosLista() -- { { nome, minutos } }
  local l = {}
  for n, ate in pairs(lerIgnorados()) do
    local falta = (tonumber(ate) or 0) - os.time()
    if falta > 0 then table.insert(l, { nome = n, min = math.ceil(falta / 60) }) end
  end
  table.sort(l, function(a, b) return a.nome < b.nome end)
  return l
end

local function valido(c)
  return c and c:isPlayer() and not c:isLocalPlayer() and not Pala.aliado(c) and not isFriend(c)
    and c:getHealthPercent() > 0 and c:getPosition() and c:getPosition().z == posz() and (Pala.comCaveira(c) or Pala.podeSemCaveira(c:getName()))
end

-- ---------------------------------------------------------------- quem bateu primeiro
local function golpe(nome, quem)
  local c = getPlayerByName(nome)
  if not c or c:isLocalPlayer() or Pala.aliado(c) then return end
  local b = briga[c:getName()]
  if not b or now - b.t > 60000 then b = { quem = quem } briga[c:getName()] = b end
  b.t = now
  if quem == "ele" then b.bateu = now end
end
onTextMessage(function(_, text)
  local t = text:lower()
  local dele = t:match("^you lose %d+ %a+ due to an attack by (.-)%.?$")
  if dele and dele:find("^an? ") then return end -- monstro
  if dele then return golpe(dele, "ele") end
  local meu = t:match("^(.-) loses %d+ %a+ due to your attack")
  if meu and not meu:find("^an? ") then golpe(meu, "eu") end
end)

-- PvP ATIVO por qualquer motivo: revidando, apanhando (mesmo de quem ainda nao tem caveira) ou voce batendo em alguem na mao.
-- E isto que chama a outra nave. Bater continua com as regras de sempre
-- marcado, mas morto ou longe: a briga acabou
function Pala.alvoVivo(t)
  local p = t:getPosition()
  return t:getHealthPercent() > 0 and p ~= nil and p.z == posz() and getDistanceBetween(pos(), p) <= 10
end
-- acabou de morrer: os golpes de antes nao contam mais. Sem isso um char via a marca do outro e os tres "socorriam" uma briga que ja tinha acabado
local morreuEm = {}
function Pala.pkMorreu(n) morreuEm[n], briga[n] = now, nil end
local function jaMorreu(n)
  if now - (morreuEm[n] or -1e9) > 20000 then return false end
  local c = getPlayerByName(n)
  return not (c and c:getHealthPercent() > 0 or briga[n]) -- voltou ou me bateu de novo: vale outra vez
end
function Pala.pvpAtivo()
  if isInPz() or hppercent() <= 0 then return end
  -- o alvo fica guardado ate 1 min depois de sumir: so conta como briga se eu estou vendo ele, ou se ele me bateu agora ha pouco.
  -- Sem isso um char segurava o alvo do outro e a briga nunca acabava
  local f = Pala.focoPk()
  if f then
    local c = getPlayerByName(f)
    if c and c:getHealthPercent() > 0 and c:getPosition() and c:getPosition().z == posz() then return f end
  end
  local nome, quando
  for n, b in pairs(briga) do
    local t = b.quem == "ele" and b.bateu or b.t
    if t and now - t < 8000 and not Pala.ignorado(n) and not Pala.protegido(n) and (not quando or t > quando) then nome, quando = n, t end
  end
  if nome then return nome end
  local t = g_game.getAttackingCreature()
  if t and t:isPlayer() and Pala.alvoVivo(t) and not Pala.aliado(t) and not Pala.ignorado(t:getName()) then return t:getName() end
end

-- VOCE ABRIU PK: marcou um player na mao e bateu nele antes de ele bater em voce. So conta com golpe dado (um clique sem querer no modo seguro nao
-- tira ninguem da hunt) e so quando nao foi o bot que escolheu o alvo. Vale ate 15 s depois do ultimo golpe, ou ate voce soltar com Esc
local abri = nil -- { n, t }
macro(200, function()
  if hppercent() <= 0 or isInPz() then abri = nil return end
  local t = g_game.getAttackingCreature()
  local n = t and t:isPlayer() and Pala.alvoVivo(t) and t:getName() or nil
  if n and (Pala.aliado(t) or Pala.protegido(n) or Pala.ignorado(n)) then n = nil end
  if abri and (n == abri.n or briga[abri.n] and now - briga[abri.n].t < 3000) then abri.t = now
  elseif n and not foco and briga[n] and briga[n].quem == "eu" and now - briga[n].t < 3000 then
    abri = { n = n, t = now }
    Pala.arquivo("revide.txt", "VOCE ABRIU PK em " .. n .. ": chamando todos")
  end
  if abri and (now - abri.t > 15000 or Pala.ignorado(abri.n) or jaMorreu(abri.n)) then abri = nil end
end)
onKeyDown(function(k) if k == "Escape" then abri = nil end end)
function Pala.abriPk() return abri and abri.n or nil end

-- divida: quem abriu PK em nos continua marcado por 15 min, mesmo se fugir. Apareceu com caveira, todos voltam nele
local divida = {}
function Pala.revideDivida(nome) return (divida[nome] or 0) > now end

-- o PK que esta em cima de mim agora (vai para os outros chars pelo arquivo da nave)
function Pala.meuPk()
  if not ligado() then return end
  local nome, quando
  for n, b in pairs(briga) do
    if now - b.t > 60000 then briga[n] = nil
    elseif Pala.ignorado(n) then -- escolhido para ignorar
    elseif b.quem == "ele" and b.bateu and now - b.bateu < 60000 and (not quando or b.bateu > quando) then
      local c = getPlayerByName(n)
      if valido(c) then nome, quando = n, b.bateu end
    end
  end
  if not nome and cfg.revideMatar then
    for n, ate in pairs(divida) do
      if ate < now then divida[n] = nil elseif not Pala.ignorado(n) and valido(getPlayerByName(n)) then return n end
    end
  end
  if not nome then -- saiu da lista de ignorados pelo botao: volta nele assim que estiver na tela com caveira
    for _, c in ipairs(getSpectators(false)) do
      if c:isPlayer() and (Pala.cobrar[c:getName():lower()] or 0) > now and not Pala.ignorado(c:getName()) and valido(c) then return c:getName() end
    end
  end
  if not nome and cfg.contaVingar then -- nos matou hoje e apareceu com caveira
    for _, c in ipairs(getSpectators(false)) do
      if c:isPlayer() and Pala.deveConta(c:getName()) and not Pala.ignorado(c:getName()) and valido(c) then return c:getName() end
    end
  end
  return nome
end

-- ---------------------------------------------------------------- alvo da nave: o lider escolhe e todos usam o mesmo
local inicio, vistoEm, desiste = nil, 0, {}
function Pala.focoPk() return foco end
function Pala.revidando() return foco ~= nil end
local doCompanheiro
local function proibido(nome) return (desiste[nome] or 0) > now or Pala.ignorado(nome) end

-- UM APANHOU, VAO TODOS: alguem da nave esta brigando, mesmo fora da minha tela. Devolve o nome do PK e quem esta apanhando
local function companheiro(nome, lider)
  local melhor, md
  local lista = Pala.naveEstados()
  if lider then table.insert(lista, lider) end
  for _, s in ipairs(lista) do
    local n = s.pvp
    if n and (not nome or n == nome) and not s.pz and (s.hp or 0) > 0 and s.pos and s.pos.z == posz() and not proibido(n) and not jaMorreu(n) and not Pala.protegido(n) then
      local d = getDistanceBetween(pos(), s.pos)
      if d <= 90 and (not md or d < md) then melhor, md = s, d end
    end
  end
  return melhor
end
function doCompanheiro(lider)
  local s = companheiro(nil, lider)
  if not s then return end
  local n = s.pvp
  local c = getPlayerByName(n)
  if c and not valido(c) then return end -- estou vendo e para mim ele nao tem caveira: bater daria red
  return n
end
-- SOBROU SO O LIDER: os outros cairam e esperam no templo. Cada golpe meu renova o PZ lock e eu ficava minutos preso aqui.
-- Paro de bater, so me curo, encosto na saida e volto para buscar a nave. Se o PK esta quase morto, termino
local soEm, soVi = -1e9, false
function Pala.recuoSo()
  if now - soEm < 250 then return soVi end
  soEm, soVi = now, false
  if not Pala.naveOn() or Pala.naveMC() or Pala.viagem() ~= "cave" or isInPz() or hppercent() <= 0 or Pala.cacaAtiva() then return false end
  local l = Pala.naveEstados()
  if #l == 0 then return false end
  for _, s in ipairs(l) do
    if (s.hp or 0) > 0 and s.pos and s.pos.z == posz() and getDistanceBetween(pos(), s.pos) <= 40 then return false end
  end
  local pk = false
  for _, c in ipairs(getSpectators(false)) do
    if c:isPlayer() and not c:isLocalPlayer() and not Pala.aliado(c) and c:getHealthPercent() > 0 and Pala.comCaveira(c) then
      if c:getHealthPercent() <= 25 then return false end
      pk = true
    end
  end
  soVi = pk
  return soVi
end
local function escolher()
  local lider = Pala.naveMC() and Pala.naveLider() or nil
  if lider then -- MC: o alvo do lider; se ele nao tem, o meu (o lider pega o meu logo em seguida)
    if lider.foco and not proibido(lider.foco) then return lider.foco end
    local meu = Pala.meuPk()
    if meu and lider.naoPk == meu then return end -- o lider soltou com Esc: todos soltam
    return meu and not proibido(meu) and meu or doCompanheiro(lider)
  end
  local caca = Pala.cacaAlvo() -- player que voce mandou cacar vem antes de todos
  if caca then
    local c = getPlayerByName(caca)
    if valido(c) and not proibido(c:getName()) then return c:getName() end
  end
  if not ligado() then return end
  if not Pala.naveOn() and not cfg.revideSolo and not cfg.amigos then return end
  if foco and not proibido(foco) and valido(getPlayerByName(foco)) then return foco end -- nao fica trocando
  local meu = Pala.meuPk()
  if meu and not proibido(meu) then return meu end
  for _, s in ipairs(Pala.naveEstados()) do if s.pk and not proibido(s.pk) and valido(getPlayerByName(s.pk)) then return s.pk end end
  local dele = doCompanheiro()
  if dele then return dele end
  local amigo = Pala.amigosPk()
  if amigo and not proibido(amigo) then return amigo end
end

local atacou, falhas, seguroAntes = 0, 0, nil
local batia, semVagaEm, doeuEm, soltei, soltas = nil, -1e9, -1e9, -1e9, 0 -- vaga de ataque: 2 chars por player
local respostaAtk
local causei, desdeFoco = 0, 0
onTextMessage(function(_, t) if foco then local n, v = t:match("^(.-) loses (%d+) %a+ due to your attack") if n and n:lower() == foco:lower() then causei, doeuEm = causei + tonumber(v), now end end end)
-- o servidor ainda conta outro char meu neste player (ele acabou de soltar): espero um instante e tento de novo, sem gastar runa nem tirar o modo seguro
onTextMessage(function(_, t)
  if not foco or not t:lower():find("multi client") then return end
  if now - (Pala.vagaNegada or -1e9) > 5000 then Pala.arquivo("revide.txt", "vaga: o servidor ainda conta outro char meu em " .. foco .. ", espero") end
  Pala.vagaNegada, falhas, atacou = now, 0, now
end)
onTextMessage(function(mode, t) if foco and now - atacou < 400 and not t:find("hitpoints") and not t:find("Using") and not t:find("mana") then respostaAtk = t end end)

-- ---------------------------------------------------------------- cacada: corta o caminho dele e, se sumir da tela, vai onde ele foi visto por ultimo
local visto = {} -- p = onde estava, dx/dy = para onde corria, t = quando
local rota = { t = -1e9 }
local semPista = false
function Pala.revideSemPista() return semPista end
function Pala.pkVisto()
  if not foco or not visto.p or visto.nome ~= foco or now - visto.t > 20000 then return end
  return { nome = foco, x = visto.p.x, y = visto.p.y, z = visto.p.z, dx = visto.dx, dy = visto.dy, idade = now - visto.t }
end
local function verAlvo(c)
  local p = c:getPosition()
  if visto.nome ~= c:getName() then visto = { nome = c:getName(), p = p, dx = 0, dy = 0, passos = {} } end
  if p.x ~= visto.p.x or p.y ~= visto.p.y or p.z ~= visto.p.z then
    if visto.mexeu and now - visto.mexeu < 700 and (p.x == visto.p.x or p.y == visto.p.y) then visto.passo = (visto.passo or now - visto.mexeu) * 0.6 + (now - visto.mexeu) * 0.4 end
    table.insert(visto.passos, { p = visto.p, t = now })
    if #visto.passos > 4 then table.remove(visto.passos, 1) end
    visto.mexeu = now
  end
  while visto.passos[1] and now - visto.passos[1].t > 1500 do table.remove(visto.passos, 1) end
  local a = visto.passos[1]
  if a and a.p.z == p.z then
    local n = #visto.passos
    visto.dx, visto.dy = (p.x - a.p.x) / n, (p.y - a.p.y) / n
  elseif now - (visto.mexeu or 0) > 600 then visto.dx, visto.dy = 0, 0 end
  visto.p, visto.t = p, now
  return p
end
-- o lider diz se ele esta fugindo: na fuga a 2a vaga de ataque e do druid (paralyze); parado, do sorcerer (dano)
local fugaAte, longeDesde = -1e9, nil
function Pala.alvoFugindo()
  if Pala.naveMC() then local L = Pala.naveLider() return L and L.fuga == true end
  return now < fugaAte
end
local function olharFuga(p)
  local d = getDistanceBetween(pos(), p)
  if d >= 3 then longeDesde = longeDesde or now else longeDesde = nil end
  if longeDesde and now - longeDesde > 500 then fugaAte = now + 5000 end
end
local function anda(q, precisao)
  rota.t, rota.q = now, { x = q.x, y = q.y, z = q.z }
  local d = getDistanceBetween(pos(), q)
  local tent = {}
  for k = precisao, precisao + 2 do tent[#tent + 1] = { precision = k } end -- bicho no caminho: chega o mais perto que der
  tent[#tent + 1] = { ignoreCreatures = true }
  return Pala.liso(q, { prec = precisao, raio = math.min(40, d + 8), max = 10, tent = tent, dono = "alvo" }) -- ele vai mudar de rumo antes de 10 passos
end
local function pisavel(q)
  local t = g_map.getTile(q)
  return t and t:isWalkable(true)
end
-- velocidade: haste sempre ligada e a arrancada da vocacao quando ele esta longe.
-- EK: utani tempo hur (5 s). RP: utamo tempo san (10 s, mas nao deixa atacar: so com ele fora do alcance). ED e MS: utani gran hur.
-- Se neste servidor a arrancada nao acelerar 2 vezes seguidas, desiste dela
local ARRANCADA = { EK = { "utani tempo hur", 3, 5000 }, RP = { "utamo tempo san", 9, 10000 } }
local cargaEm, cargaFalhou = -1e9, 0
local function carga(d)
  if hppercent() <= cfg.hpCritico then return end
  if (not hasHaste() or isParalyzed()) and now - cargaEm > 1000 and Pala.haste() then return end
  local a = ARRANCADA[cfg.voc]
  if not a or d < a[2] or cargaFalhou >= 2 or now - cargaEm < a[3] then return end
  local ok, antes = pcall(function() return player:getSpeed() end)
  if not Pala.cast(a[1]) then return end
  cargaEm = now
  schedule(900, function()
    local ok2, depois = pcall(function() return player:getSpeed() end)
    if ok and ok2 and tonumber(antes) and tonumber(depois) and antes > 0 then cargaFalhou = depois > antes * 1.03 and 0 or cargaFalhou + 1 end
  end)
end

-- MC nunca sai da tela do lider: passou de 5 sqm, volta para perto dele antes de qualquer coisa
local COLEIRA = 6
local function longeDoLider(p)
  if p and getDistanceBetween(pos(), p) <= 6 then return end -- com o alvo perto na tela, quem manda e a posicao em volta dele
  local L = Pala.naveMC() and Pala.naveLider()
  if not L or not L.pos or L.pos.z ~= posz() then return end
  local d = getDistanceBetween(pos(), L.pos)
  return d > COLEIRA and L.pos or nil
end

-- lugar do mage: a uns 3 sqm do alvo (encostado ele apanha a toa), na FRENTE dele ou do lado, nunca atras, e a 2 ou mais do EK:
-- o exori gran acerta os 8 quadrados em volta do EK
local function posEk()
  local lista = Pala.naveEstados()
  local L = Pala.naveMC() and Pala.naveLider()
  if L then table.insert(lista, L) end
  for _, s in ipairs(lista) do
    if s.voc == "EK" then
      local c = getPlayerByName(s.nome)
      local o = c and c:getPosition()
      if o and o.z == posz() then return o end
    end
  end
end
local ultRumo = { x = 0, y = 0, t = -1e9 } -- para onde ele corria: parado, a frente continua sendo aquela
local vagaAntes
local function livreVer(a, b) -- a linha entre os dois tem parede?
  local ok, v = pcall(function() return g_map.isSightClear(a, b, false) end)
  return not ok or v ~= false
end
local function vagaDoMage(p, ek, corre, cola) -- cola: em vez de longe, o quadrado livre colado nele, de preferencia na frente
  local eu = pos()
  if corre then
    local m = math.max(math.abs(visto.dx), math.abs(visto.dy), 0.01)
    ultRumo = { x = visto.dx / m, y = visto.dy / m, t = now }
  end
  local ux, uy = ultRumo.x, ultRumo.y
  if now - ultRumo.t > 4000 then ux, uy = 0, 0 end
  if ux == 0 and uy == 0 and ek then -- nunca correu: a frente e o lado oposto ao EK, por onde ele fugiria
    local m = math.max(math.abs(p.x - ek.x), math.abs(p.y - ek.y), 1)
    ux, uy = (p.x - ek.x) / m, (p.y - ek.y) / m
  end
  -- onde ele vai estar quando eu chegar
  local a = p
  if corre then
    local meu, dele = Pala.duraPasso(0), visto.passo or 200
    local longe = math.max(0, getDistanceBetween(eu, p) - 2)
    for k = 1, math.max(1, math.min(5, math.ceil(longe * meu / dele) + 1)) do
      local q = { x = math.floor(p.x + visto.dx * k + 0.5), y = math.floor(p.y + visto.dy * k + 0.5), z = p.z }
      if not pisavel(q) then break end
      a = q
    end
  end
  local outros = {} -- o outro mage: cada um de um lado, para fechar as duas saidas
  local L = Pala.naveMC() and Pala.naveLider()
  local lista = Pala.naveEstados()
  if L then table.insert(lista, L) end
  for _, s in ipairs(lista) do
    local c = s.voc ~= "EK" and s.nome ~= player:getName() and getPlayerByName(s.nome)
    if c and c:getPosition() and c:getPosition().z == p.z then table.insert(outros, c:getPosition()) end
  end
  local melhor, nota
  for x = -4, 4 do for y = -4, 4 do
    local q = { x = a.x + x, y = a.y + y, z = a.z }
    local aqui = q.x == eu.x and q.y == eu.y
    local d = math.max(math.abs(x), math.abs(y))
    local hoje = getDistanceBetween(q, p) -- tambem nao encosta em onde ele esta agora
    if cola and d >= 1 and d <= 2 and hoje >= 1 or not cola and d >= 2 and hoje >= 2 and (not ek or getDistanceBetween(q, ek) >= 2) then
      local t = g_map.getTile(q)
      if t and (aqui or t:isWalkable() and not t:hasCreature()) and not Pala.corEscada(q) and t:canShoot() then
        local n = d == 3 and 0 or d == 2 and 1.5 or 2.5
        if cola then n = d == 1 and 0 or 8 end
        local f = x * ux + y * uy -- maior que zero: na frente dele
        if ux ~= 0 or uy ~= 0 then n = n + (f < -0.5 and 9 - f * 2 or f < 1 and 2.5 or 0) end
        n = n + getDistanceBetween(eu, q) * 0.9 - (aqui and 1.5 or 0)
        if vagaAntes and vagaAntes.x == q.x and vagaAntes.y == q.y then n = n - 1 end
        if not cola then for _, o in ipairs(outros) do if getDistanceBetween(o, q) <= 1 then n = n + 2 end end end
        if not livreVer(q, a) then n = n + 20 end -- com parede no meio nao da para bater
        if not nota or n < nota then melhor, nota = q, n end
      end
    end
  end end
  vagaAntes = melhor
  return melhor
end

-- sem o follow do servidor, que so anda ATRAS e reage tarde: cada passo dele ja recalcula a corrida para a FRENTE dele
local function perseguir(c, p)
  if not Pala.naveMC() then olharFuga(p) end
  if Pala.voltando() or cfg.pvpKite then return end
  if g_game.getChaseMode() == 1 then g_game.setChaseMode(0) end
  if g_game.isFollowing() then g_game.cancelFollow() end
  local lider = longeDoLider(p)
  if lider then return anda(lider, 2) end
  local d = getDistanceBetween(pos(), p)
  local corre = math.abs(visto.dx) + math.abs(visto.dy) > 0.4 and now - (visto.mexeu or 0) < 700
  carga(d)
  local ek = cfg.voc ~= "EK" and posEk() or nil
  local cola = Pala.devoColar(ek ~= nil)
  if cfg.voc == "ED" or cfg.voc == "MS" or ek or not cola then -- paladin sozinho continua colando, como o EK
    if cola and d <= 1 and not corre then -- ja estou colado e ele parou
      if getDistanceBetween(Pala.fimDoCaminho(), p) > 1 then rota.q = nil Pala.pararPassos() end
      return
    end
    local q = vagaDoMage(p, ek, corre, cola)
    if q then
      if getDistanceBetween(pos(), q) == 0 then
        if getDistanceBetween(Pala.fimDoCaminho(), q) > 0 then rota.q = nil Pala.pararPassos() end
        return
      end
      if anda(q, 0) ~= false then return end
    end
    if cola and d > 1 then return anda(p, 1) end
    if d > 3 then return anda(p, 3) end
    return -- sem vaga boa e ja perto: fica onde esta, nao encosta
  end
  if not corre then
    if d > 1 then
      anda(p, 1)
    elseif getDistanceBetween(Pala.fimDoCaminho(), p) > 1 then rota.q = nil Pala.pararPassos() end -- ele parou: nao passa direto
    return
  end
  -- todos sempre colados: colado, entra no quadrado logo na frente dele; longe, no maximo 2 a frente, que e onde ele chega junto comigo
  local frente = d <= 2 and 1 or 2
  if d > 2 then -- corta caminho: o primeiro quadrado a frente dele em que eu chego junto ou antes
    local meu, dele = Pala.duraPasso(0), visto.passo or 200
    for k = 1, 5 do
      local q = { x = math.floor(p.x + visto.dx * k + 0.5), y = math.floor(p.y + visto.dy * k + 0.5), z = p.z }
      if not pisavel(q) then break end
      if (math.abs(q.x - posx()) + math.abs(q.y - posy())) * meu <= k * dele then frente = k break end
    end
  end
  for k = frente, 1, -1 do
    local q = { x = math.floor(p.x + visto.dx * k + 0.5), y = math.floor(p.y + visto.dy * k + 0.5), z = p.z }
    if pisavel(q) then
      if getDistanceBetween(pos(), q) == 0 then return end -- ja estou na frente dele
      if anda(q, (cfg.voc == "EK" or d <= 2) and 0 or 1) ~= false then return end
      break
    end
  end
  anda(p, 1)
end

-- sumiu da tela: a pista mais nova, minha ou de qualquer char da nave
local function pista()
  local m = visto.nome == foco and visto.p and { p = visto.p, dx = visto.dx, dy = visto.dy, idade = now - visto.t } or nil
  local lista = Pala.naveEstados()
  local L = Pala.naveMC() and Pala.naveLider()
  if L then table.insert(lista, L) end
  for _, s in ipairs(lista) do
    local v = s.pkV
    if v and v.nome == foco and (not m or v.idade + 150 < m.idade) then
      m = { p = { x = v.x, y = v.y, z = v.z }, dx = v.dx or 0, dy = v.dy or 0, idade = v.idade }
    end
  end
  return m
end
local procurou
local function procurar() -- false: acabou a pista
  if hppercent() <= cfg.hpCritico or Pala.voltando() then return not Pala.naveMC() end
  local s = companheiro(foco, Pala.naveMC() and Pala.naveLider() or nil)
  if s and getDistanceBetween(pos(), s.pos) > 5 then -- ainda apanhando longe de mim: corre ate ele, sem parar em bicho
    semPista, rota.q = false, nil
    local d = getDistanceBetween(pos(), s.pos)
    carga(d)
    if Pala.liso(s.pos, { prec = 2, raio = math.min(120, d * 2 + 20), max = 25, dono = "alvo", tent = { { pisoLimpo = true, precision = 2 }, { precision = 3 }, { ignoreCreatures = true } } }) then return true end
  end
  if Pala.naveMC() then return false end -- quem procura e o lider; o MC segue ele
  local m = pista()
  if not m or m.idade > 15000 or m.p.z ~= posz() then return false end
  if m.idade < 1200 then procurou = nil end
  -- escada ou buraco colado em onde ele sumiu: foi por ali
  local melhor, md
  if m.idade > 400 then
    for x = -2, 2 do for y = -2, 2 do
      local q = { x = m.p.x + x, y = m.p.y + y, z = m.p.z }
      local cor = g_map.getMinimapColor(q)
      if cor >= 210 and cor <= 213 then
        local k = math.max(math.abs(x), math.abs(y)) - (x * m.dx + y * m.dy > 0 and 1 or 0)
        if not md or k < md then melhor, md = q, k end
      end
    end end
  end
  if melhor then anda(melhor, 0) return true end
  local q = m.p
  for k = 5, 1, -1 do
    local f = { x = math.floor(m.p.x + m.dx * k + 0.5), y = math.floor(m.p.y + m.dy * k + 0.5), z = m.p.z }
    if pisavel(f) then q = f break end
  end
  if getDistanceBetween(pos(), q) <= 1 then
    procurou = procurou or now
    if now - procurou > 4000 then return false end
  else anda(q, 1) carga(getDistanceBetween(pos(), q)) end
  return true
end
-- so quem VOCE soltou (Esc): entrar na PZ tambem marcava o "desiste" por 8 s, e os MCs largavam o PK achando que era ordem do lider
local soltos = {}
function Pala.naoPk() for n, t in pairs(soltos) do if t > now then return n end end end
local cacava = false
local function voltarACaca() -- a perseguicao tirou o char do caminho: pega o ponto mais perto; sem nenhum por perto, refaz pelo templo
  schedule(500, function()
    if foco or Pala.naveMC() or hppercent() <= 0 or not cacava then return end
    if Pala.cacaAtiva() then cacava = false return end -- ainda estou cacando o player: cacar.lua continua o rastro
    cacava = false
    if not cfg.querCacar and CaveBot.isOff() then return end -- voce mandou parar
    if Pala.cacando() and CaveBot.isOff() then return end -- ja esta em viagem
    CaveBot.setOn()
    TargetBot.setOn()
    if CaveBot.gotoNextWaypointInRange() == false and cfg.rotas[storage._configs.cavebot_configs.selected] then Pala.voltarTemplo("fim da briga, longe da hunt", "cave") end
  end)
end
local function largar(motivo)
  if not foco then return end
  voltarACaca()
  if motivo == "morreu" then Pala.pkMorreu(foco) end
  local t = g_game.getAttackingCreature()
  if t and t:isPlayer() and t:getName() == foco then g_game.cancelAttack() end
  if g_game.getChaseMode() == 1 then g_game.setChaseMode(0) end
  semPista, procurou, rota = false, nil, { t = -1e9 }
  Pala.arquivo("revide.txt", "fim: " .. foco .. " (" .. motivo .. "), tirei " .. causei .. " de vida em " .. math.floor((now - desdeFoco) / 1000) .. " s")
  Pala.aviso("REVIDE: fim. " .. foco .. " " .. motivo .. ".", "ok")
  foco, inicio, falhas = nil, nil, 0
  if seguroAntes ~= nil and not Pala.maoFechada() then g_game.setSafeFight(seguroAntes) seguroAntes = nil end
end
Pala.revideLargar = function(motivo) if foco then Pala.cobrar[foco:lower()] = nil desiste[foco], divida[foco], soltos[foco] = now + 30000, nil, now + 25000 largar(motivo) end end

-- quem o botao IGNORAR pega: o foco da nave, o player que estou atacando, quem me bateu por ultimo, o foco dos outros chars, quem ainda esta marcado
function Pala.quemIgnorar()
  local function serve(n) return n and not Pala.meuChar(n) and not Pala.ignorado(n) and n or nil end
  if serve(foco) then return foco end
  local t = g_game.getAttackingCreature()
  if t and t:isPlayer() and not Pala.aliado(t) and serve(t:getName()) then return t:getName() end
  local u = Pala.ultimoPk
  if u and now - u.t < 120000 and serve(u.nome) then return u.nome end
  local lista = Pala.naveEstados()
  local L = Pala.naveMC() and Pala.naveLider()
  if L then table.insert(lista, L) end
  for _, s in ipairs(lista) do if serve(s.foco) or serve(s.pk) then return serve(s.foco) or s.pk end end
  local nome, ate
  for n, x in pairs(divida) do if x > now and serve(n) and (not ate or x > ate) then nome, ate = n, x end end
  return nome
end
function Pala.ignorarAlvo(nome)
  nome = nome or Pala.quemIgnorar()
  if not nome then return Pala.aviso("Nenhum player para ignorar agora.") end
  lerIgnorados(true)
  for n, x in pairs(ignorados) do if (tonumber(x) or 0) <= os.time() then ignorados[n] = nil end end
  ignorados[nome:lower()] = os.time() + cfg.ignorarMin * 60
  gravarIgnorados()
  Pala.arquivo("revide.txt", "IGNORAR " .. nome .. " por " .. cfg.ignorarMin .. " min")
  Pala.aviso("Ignorando " .. nome .. " por " .. cfg.ignorarMin .. " min. De volta a hunt.", "ok")
end
-- tira so este da lista e volta a bater nele. O aviso aos outros chars e o proprio arquivo
function Pala.voltarABater(nome)
  lerIgnorados(true)
  if not ignorados[nome:lower()] then return end
  ignorados[nome:lower()] = nil
  gravarIgnorados()
  Pala.arquivo("revide.txt", "VOLTAR A BATER em " .. nome)
  local c = getPlayerByName(nome)
  local sem = c and not Pala.comCaveira(c)
  Pala.aviso(sem and nome .. " fora da lista, mas esta SEM caveira. Marque ele na mao para bater." or nome .. " fora da lista. A nave bate nele de novo.", "perigo")
end
function Pala.pararDeIgnorar()
  if #Pala.ignoradosLista() == 0 then return Pala.aviso("Ninguem esta sendo ignorado.") end
  ignorados = {}
  gravarIgnorados()
  Pala.arquivo("revide.txt", "IGNORAR: lista limpa")
  Pala.aviso("Ninguem mais e ignorado: a nave volta a revidar.", "perigo")
end
-- acabou de entrar na lista (o botao pode ter sido clicado em outro client): solta o ataque e volta para a hunt
local jaIgnorava = nil
macro(200, function()
  local agora = {}
  for _, x in ipairs(Pala.ignoradosLista()) do agora[x.nome] = x.min end
  for n in pairs(jaIgnorava and agora or {}) do
    if not jaIgnorava[n] then
      for d in pairs(divida) do if d:lower() == n then divida[d] = nil end end
      local t = g_game.getAttackingCreature()
      local nele = t and t:isPlayer() and t:getName():lower() == n
      if nele then g_game.cancelAttack() end
      if foco and foco:lower() == n then largar("ignorado")
      elseif nele and not isInPz() then cacava = cacava or CaveBot.isOn() or cfg.querCacar == true voltarACaca() end
    end
  end
  for n, falta in pairs(jaIgnorava or {}) do
    if not agora[n] and falta > 1 then Pala.cobrar[n] = now + 900000 end -- tirado pelo botao, nao pelo tempo
  end
  for n in pairs(agora) do Pala.cobrar[n] = nil end
  jaIgnorava = agora
end)

macro(100, function()
  if hppercent() <= 0 then return largar("eu morri") end
  if not ligado() and not Pala.cacaAlvo() then return largar("desligado") end
  if isInPz() then if foco then desiste[foco] = now + 8000 end return largar("ficou para tras, estou na PZ") end -- senao liga e desliga na beira da PZ
  if Pala.reforcoSai(player:getName()) then return largar("na briga lutam so 3: eu saio") end
  if Pala.recuoSo() then
    local t = g_game.getAttackingCreature()
    if t and t:isPlayer() then g_game.cancelAttack() end
    return largar("fiquei sozinho: volto ao templo para buscar a nave")
  end
  if Pala.naveMC() and not Pala.naveVez(true) then return largar("fora da vez (maximo 3 MCs em player)") end
  if Pala.naveMC() and not cfg.revideSolo then -- a nave ja foi para o templo: sozinho ele so morreria e renovaria o PZ lock
    local L = Pala.naveLider()
    if L and L.pz and L.pos and (L.pos.z ~= posz() or getDistanceBetween(pos(), L.pos) > 15) then
      -- o lider MORREU ou foi embora e o PK esta em cima de mim: parar de bater nao salva, so entrega a morte (14 vezes em 26 e 27/12, morto em 0 a 4 s)
      local n = foco or Pala.meuPk()
      local c, b = n and getPlayerByName(n), n and briga[n]
      if not (c and valido(c) and (foco and hasPzLock() or b and b.bateu and now - b.bateu < 8000)) then return largar("a nave esta no templo, saindo da briga") end
    end
  end
  if foco and Pala.ignorado(foco) then divida[foco] = nil return largar("ignorado") end
  local nome = escolher()
  if foco and nome ~= foco then
    local L = Pala.naveMC() and Pala.naveLider()
    if L and L.naoPk == foco then return largar("solto pelo lider") end
    if not nome and now - vistoEm < (cfg.revideMatar and 60000 or 6000) then nome = foco else largar(nome and "saiu do foco" or "sumiu") end
  end
  if not nome then return end
  local c = getPlayerByName(nome)
  if not valido(c) then
    if not foco then
      local s = not c and hppercent() > cfg.hpCritico and not Pala.voltando() and companheiro(nome, Pala.naveMC() and Pala.naveLider() or nil)
      if not s then return end
      foco, inicio, falhas, seguroAntes = nome, pos(), 0, g_game.isSafeFight()
      causei, desdeFoco, vistoEm, semPista, batia, doeuEm, soltas = 0, now, now, false, nil, -1e9, 0
      cacava = CaveBot.isOn() or cacava and cfg.querCacar
      Pala.arquivo("revide.txt", "SOCORRO a " .. s.nome .. ": " .. nome .. " bateu nele a " .. getDistanceBetween(pos(), s.pos) .. " sqm de mim, indo")
      Pala.aviso("SOCORRO: " .. nome .. " bateu em " .. s.nome .. "!", "perigo")
      playSound("/sounds/Player_Attack.ogg")
    end
    if c and c:getHealthPercent() <= 0 then desiste[foco], divida[foco] = now + 5000, nil return largar("morreu") end
    if c and c:getPosition() and c:getPosition().z == posz() then desiste[foco] = now + 1000 return largar("ficou sem caveira") end -- na hora: seguir batendo daria red
    if not c and companheiro(foco, Pala.naveMC() and Pala.naveLider() or nil) then vistoEm = now end
    if now - vistoEm > (cfg.revideMatar and 60000 or 6000) then return largar("sumiu") end
    if CaveBot.isOn() then CaveBot.delay(600) end
    if cfg.revideMatar and not cfg.pvpKite and not procurar() then
      semPista = true -- MC: volta a seguir o lider, mas continua marcado
      if not Pala.naveMC() and now - vistoEm > 6000 then return largar("escapou, continua marcado") end
    end
    return
  end
  if not foco then
    foco, inicio, falhas, seguroAntes = nome, pos(), 0, g_game.isSafeFight()
    causei, desdeFoco, batia, doeuEm, soltas = 0, now, nil, -1e9, 0
    cacava = CaveBot.isOn() or cacava and cfg.querCacar
    Pala.arquivo("revide.txt", "REVIDE em " .. nome .. ", caveira " .. (CAVEIRA[c:getSkull()] or "nenhuma") .. ", em " .. posx() .. "," .. posy() .. "," .. posz())
    Pala.aviso("REVIDE: todos em " .. nome .. "!", "perigo")
    playSound("/sounds/Player_Attack.ogg")
  end
  vistoEm, semPista, procurou = now, false, nil
  if cfg.revideMatar then divida[nome] = now + 900000 end
  local p = c:getPosition()
  -- lider: o CaveBot fica ligado, so espera
  if CaveBot.isOn() then CaveBot.delay(600) end
  local bato = Pala.souAtacante()
  if bato ~= batia then
    batia = bato
    if not bato then semVagaEm = now end
    Pala.arquivo("revide.txt", bato and "vaga: eu bato" or "vaga: nao bato, ajudo")
  end
  if not bato then -- so 2 MCs podem bater no mesmo player: este cura, fecha com parede e bloqueia com o corpo
    if g_game.getAttackingCreature() == c then g_game.cancelAttack()
    elseif doeuEm > semVagaEm + 1500 and now - doeuEm < 2500 and now - soltei > 700 and soltas < 12 then -- o client ja soltou, mas o servidor continua batendo por mim e segura a vaga dos outros
      soltei, soltas = now, soltas + 1
      if soltas == 1 then Pala.arquivo("revide.txt", "vaga: o servidor ainda me conta como atacante, soltando de novo") end
      g_game.cancelAttackAndFollow()
    end
    return
  end
  -- modo seguro LIGADO: o proprio servidor recusa bater em quem nao tem caveira
  if not CAVEIRA[c:getSkull()] and Pala.podeSemCaveira(nome) then if g_game.isSafeFight() then g_game.setSafeFight(false) end
  elseif not g_game.isSafeFight() and falhas < 100 and not Pala.maoFechada() then g_game.setSafeFight(true) end
  if Pala.vagaNegada and g_game.getAttackingCreature() == c and now - atacou > 250 then Pala.vagaNegada = nil end -- aceitou: a vaga e minha
  if g_game.getAttackingCreature() ~= c and now - atacou > 300 then
    if now - atacou < 1200 then falhas = falhas + 1 end
    if falhas == 5 then -- com caveira conferida: tira o modo seguro, que neste servidor as vezes recusa
      Pala.arquivo("revide.txt", "ataque recusado em " .. nome .. ": " .. tostring(respostaAtk or "sem resposta"))
      falhas = 100
      g_game.setSafeFight(false)
    elseif falhas >= 112 then -- nem assim: espera um pouco, sem largar o alvo
      if falhas == 112 then Pala.arquivo("revide.txt", "ataque ainda recusado: " .. tostring(respostaAtk or "sem resposta")) end
      atacou, falhas = now + 1500, 100
      return
    end
    atacou = now
    if g_game.isFollowing() then g_game.cancelFollow() end
    g_game.attack(c)
  elseif g_game.getAttackingCreature() == c and now - atacou > 2000 and falhas < 100 then falhas = 0 end
  if not cfg.revideMatar and getDistanceBetween(inicio, p) > 25 then return Pala.revideLargar("fugiu para longe") end
end)

-- morreu entre uma olhada e outra
onCreatureHealthPercentChange(function(c, hp)
  if foco and hp <= 0 and c:isPlayer() and c:getName() == foco then
    Pala.cobrar[foco:lower()] = nil
    desiste[foco], divida[foco] = now + 5000, nil
    largar("morreu")
  end
end)

-- player que VOCE marcou (ou o lider marcou): a mesma corrida, sem precisar de follow
function Pala.correrAtras()
  if Pala.questAtiva() then return end
  if not cfg.pvpCorrer or Pala.reforcoSai(player:getName()) or Pala.recuoSo() or foco or cfg.pvpKite or isInPz() or hppercent() <= cfg.hpCritico then return end
  local c = Pala.alvoDoLider() or g_game.getAttackingCreature() -- MC sem vaga para bater tambem corre junto, para trapar e jogar MW
  if not c or not c:isPlayer() or Pala.aliado(c) or not c:getPosition() or c:getPosition().z ~= posz() then return end
  return c
end
local naMao, tickEm = false, -1
local function tick()
  if tickEm == now then return end
  tickEm = now
  if Pala.questAtiva() then return end -- quest: ninguem sai da fila atras de player, e o Knight e dirigido na mao. Bater continua
  local c
  if foco then c = getPlayerByName(foco) if not valido(c) or hppercent() <= 0 then return end else c = Pala.correrAtras() end
  if not c and naMao then naMao = false cacava = CaveBot.isOn() voltarACaca() end
  if c and not foco and CaveBot.isOn() then naMao = true end
  if not c or #Pala.teclasDeAndar() > 0 or Pala.salvarAnda() then return end -- voce esta andando na mao, ou a nave esta colando em quem ficou sem mana: nao puxa
  if not foco and CaveBot.isOn() then CaveBot.delay(400) end
  perseguir(c, verAlvo(c))
end
macro(50, tick)
-- nao espera o relogio: ele deu um passo, ou eu dei, a corrida e recalculada na hora
onCreaturePositionChange(function(c, novo, velho)
  if not novo or not velho or not c:isPlayer() or c:isLocalPlayer() then return end
  local n = c:getName()
  if n ~= foco then local a = Pala.alvoDoLider() or g_game.getAttackingCreature() if not a or not a:isPlayer() or a:getName() ~= n then return end end
  schedule(1, tick)
end)
Pala.aoAndar(function() if foco or Pala.correrAtras() then tick() end end)

-- servidor pediu para tirar o modo seguro mesmo com caveira: so entao tira, com a caveira conferida
onTextMessage(function(_, text)
  if not foco or not text:lower():find("secure mode") then return end
  local c = getPlayerByName(foco)
  if valido(c) then falhas = 100 g_game.setSafeFight(false) atacou = 0 end
end)

-- Esc: solta e nao pega o mesmo de novo por 30 s
onKeyDown(function(k) if k == "Escape" then Pala.revideLargar("solto por voce") end end)

-- enquanto revida, o TargetBot nao troca o alvo para monstro, e o revide antigo (que nao olha caveira) fica desligado
schedule(1500, function()
  local C = TargetBot and TargetBot.Creature
  if C and C.attack and not C.odinRevide then
    C.odinRevide = true
    local original = C.attack
    C.attack = function(...) if Pala.revidando() or Pala.alvoMarcado() then return end return original(...) end
  end
end)
macro(1000, function()
  if cfg.revide and type(storage.RevideFight) == "table" then storage.RevideFight.enabled = false end
end)
