-- CACAR PLAYER: voce da um nome, o bot usa exiva, descobre em que hunt ele esta, a nave vai ate la, acha e bate.
-- O exiva so diz a direcao e se esta perto, longe ou muito longe. O bot cruza isso com o lugar de cada hunt que ele conhece,
-- pergunta de novo na sala dos teleportes (outro ponto do mapa) e, dentro da hunt, vai apertando ate ver o alvo na tela.
Pala.usarAba("PVP")
for k, v in pairs({ cacaMin = 20, cacaSemCaveira = false, cacaNome = "" }) do if cfg[k] == nil then cfg[k] = v end end
local ARQ = "/bot/" .. modules.game_bot.contentsPanel.config:getCurrentOption().text .. "/nave/cacar.json"
local EU = player:getName()
local TEMPLO = { x = 2047, y = 2050, z = 7 }
local SALA = { x = 2070, y = 1836, z = 6 } -- meio da sala dos teleportes das hunts
local function perto(a, b) return a.z == b.z and getDistanceBetween(a, b) or 999 end
local function anota(t) Pala.arquivo("caca.txt", t) end

local fase, status = nil, "" -- nil parado | "ler" | "ir" | "rastrear" | "espreita"
local leituras, exivaEm, respondeu, offline = {}, -1e9, true, nil
local descartadas, indoPara, mudouEm, desdeFase = {}, nil, -1e9, 0
local function alvo() return cfg.caca and cfg.caca.nome or nil end
function Pala.cacaAlvo() return not Pala.naveMC() and alvo() or nil end
function Pala.cacaAtiva() return alvo() ~= nil and fase ~= nil and fase ~= "espreita" and not Pala.naveMC() end
-- SOCORRO, DE GUARDA: o PK fugiu, mas volta. Em vez de ir embora, a nave espera na PZ da entrada da hunt atacada: ele tem de passar por ali
function Pala.cacaGuardando() return fase == "guarda" and not Pala.naveMC() end
function Pala.cacaHunt() return Pala.cacaAtiva() and indoPara or nil end
-- o lider conta para os MCs quem estamos cacando e se vale bater sem caveira
function Pala.cacaEstado() return alvo() and { n = alvo(), s = (cfg.cacaSemCaveira or cfg.caca.abri) and true or nil, c = Pala.cacaCorre() or nil, t = status } or nil end
function Pala.cacaInfo()
  if Pala.naveMC() then
    local L = Pala.naveLider()
    if L and type(L.caca) == "table" and L.caca.n then return L.caca.n, tostring(L.caca.t or "") end
    return
  end
  if alvo() then return alvo(), status end
end
-- correndo atras do rastro: a nave inteira passa reto pelos bichos
function Pala.cacaCorre()
  if Pala.revidando() or isInPz() then return false end
  if Pala.naveMC() then local L = Pala.naveLider() return L ~= nil and L ~= false and type(L.caca) == "table" and L.caca.c == true end
  return Pala.cacaAtiva() and (fase == "rastrear" or fase == "ir")
end
-- Passa reto, sem parar. So mira no bicho que esta NA FRENTE, no caminho do player: as magias saem correndo e abrem a passagem antes de
-- chegar nele. Preso de verdade (0,35 s), bate no que fecha a passagem. O modo "perseguir alvo" do jogo tem de estar desligado:
-- com ele o servidor larga o caminho e leva o char ate o bicho marcado
local preso, chaseAntes = { t = 0 }, nil
local rumoD, bati = nil, -1e9 -- para onde estou correndo
function Pala.correrDireto(dest, parado)
  local p = pos()
  if g_game.getChaseMode() == 1 then chaseAntes = true g_game.setChaseMode(0) end
  if parado or not preso.p or perto(p, preso.p) >= 1 then
    if preso.p and preso.p.z == p.z and perto(p, preso.p) <= 3 and perto(p, preso.p) >= 1 then rumoD = { x = p.x - preso.p.x, y = p.y - preso.p.y } end
    preso = { p = p, t = now }
  end
  local c = g_game.getAttackingCreature()
  if c and not c:isMonster() then return end
  local travado = not parado and now - preso.t > 350 + (Pala.eco or 0)
  local dx, dy = 0, 0
  if dest and dest.z == p.z then dx, dy = dest.x - p.x, dest.y - p.y end
  if rumoD and perto(p, dest or p) > 4 then dx, dy = rumoD.x, rumoD.y end -- longe do destino vale a direcao em que estou andando
  local tam = math.sqrt(dx * dx + dy * dy)
  local function serve(m)
    if not m:isMonster() or m:getHealthPercent() <= 0 then return end
    local q = m:getPosition()
    local d = perto(p, q)
    if parado then return d <= 3 and d * 100 + m:getHealthPercent() or nil end
    if d > (travado and 1 or 3) then return end
    local x, y = q.x - p.x, q.y - p.y
    local cos = tam > 0 and (x * dx + y * dy) / (tam * math.max(0.1, math.sqrt(x * x + y * y))) or 0
    if not travado and cos < 0.7 then return end -- do lado ou atras: deixa para tras
    return d * 100 - cos * 150 + m:getHealthPercent() * 0.5
  end
  if c and serve(c) then return end -- continua no mesmo ate abrir
  local melhor, nota
  for _, m in ipairs(getSpectators(false)) do
    local n = serve(m)
    if n and (not nota or n < nota) then melhor, nota = m, n end
  end
  if melhor then if now - bati > 200 then bati = now attack(melhor) end
  elseif c then g_game.cancelAttack() end
end
function Pala.podeSemCaveira(nome)
  if not nome then return false end
  if cfg.abrirJunto then -- um char meu, aqui do lado, abriu PK nele
    if Pala.abriPk() == nome then return true end
    for _, s in ipairs(Pala.naveEstados()) do if s.ab == nome and (s.hp or 0) > 0 then return true end end
    local l = Pala.naveMC() and Pala.naveLider()
    if l and l.ab == nome then return true end
  end
  if alvo() and not Pala.naveMC() then return (cfg.cacaSemCaveira == true or cfg.caca.abri == true) and alvo():lower() == nome:lower() end
  local L = Pala.naveMC() and Pala.naveLider()
  return L ~= nil and L ~= false and type(L.caca) == "table" and L.caca.s == true and tostring(L.caca.n):lower() == nome:lower()
end

-- ---------------------------------------------------------------- exiva
local GRAU = { north = 90, ["north-east"] = 45, east = 0, ["south-east"] = -45, south = -90, ["south-west"] = -135, west = 180, ["north-west"] = 135 }
-- os limites mudam de servidor para servidor (100 e 274 no antigo, 50 e 150 em outros): as faixas ficam folgadas de proposito
local function entender(t)
  local l = t:lower()
  local n = alvo():lower()
  if l:sub(1, #n) ~= n then return end
  local r = { t = now, p = pos() }
  if l:find("standing next to you") then r.min, r.max, r.dz = 0, 5, 0
  elseif l:find("is above you") then r.min, r.max, r.dz = 0, 5, -1
  elseif l:find("is below you") then r.min, r.max, r.dz = 0, 5, 1
  else
    r.g = GRAU[l:match("to the ([%a%-]+)") or ""]
    if not r.g then return end
    if l:find("higher level") then r.min, r.max, r.dz = 4, 110, -1
    elseif l:find("lower level") then r.min, r.max, r.dz = 4, 110, 1
    elseif l:find("very far") then r.min, r.max = 140, 1e9
    elseif l:find("far to the") then r.min, r.max = 50, 290
    else r.min, r.max, r.dz = 4, 110, 0 end
  end
  r.texto = t
  return r
end
onTextMessage(function(_, t)
  if not alvo() then return end
  local l = t:lower()
  if now - exivaEm < 2500 and (l:find("not online") or l:find("does not exist") or l:find("nao esta online") or l:find("name is not")) then
    respondeu, offline = true, now
    return
  end
  local r = entender(t)
  if not r then return end
  respondeu, offline = true, nil
  for i = #leituras, 1, -1 do if perto(leituras[i].p, r.p) <= 12 then table.remove(leituras, i) end end -- mesmo lugar: so vale a mais nova
  table.insert(leituras, r)
  if #leituras > 8 then table.remove(leituras, 1) end
  anota("exiva em " .. r.p.x .. "," .. r.p.y .. "," .. r.p.z .. ": " .. t)
end)
local pediu
local function perguntar(cada)
  if not respondeu then cada = math.min(cada, 900) end -- a cura e o exiva dividem o tempo: o servidor recusou, pergunta de novo logo
  if now - exivaEm < cada or hppercent() < 40 or mana() < 20 then pediu = nil return end
  -- magia e cura gastam a mesma vez: segura as duas por um instante (a cura so com vida boa) e pergunta assim que liberar
  pediu = pediu or now
  if now - pediu < 1500 then
    if not isInPz() then Pala.exivaQuer = now + 220 end
    if Pala.recarga(1) < 1 or Pala.recarga(2) < 1 then return end
  end
  pediu, Pala.exivaQuer = nil, 0
  exivaEm, respondeu = now, false
  say('exiva "' .. alvo() .. '"')
end
local function ultima(ate) local r = leituras[#leituras] return r and now - r.t < (ate or 6000) and r or nil end

-- ---------------------------------------------------------------- onde fica cada hunt
local pontos, filaPontos = {}, nil
local function carregar() -- um arquivo por vez, para o client nao engasgar
  if not filaPontos then filaPontos = {} for nome in pairs(cfg.rotas) do table.insert(filaPontos, nome) end end
  local nome = table.remove(filaPontos)
  if not nome then return true end
  local l = {}
  for _, item in ipairs(Config.load("cavebot_configs", nome) or {}) do
    local x, y, z = tostring(item[2]):match("^%s*(%d+)%s*,%s*(%d+)%s*,%s*(%d+)")
    if item[1] == "goto" and x then table.insert(l, { x = tonumber(x), y = tonumber(y), z = tonumber(z) }) end
  end
  local r = cfg.rotas[nome]
  local f = type(r) == "table" and r[#r]
  if #l == 0 and f and f.x then l = { { x = f.x, y = f.y, z = f.z } } end
  pontos[nome] = l
  return false
end
local function bate(r, q, folga) -- este quadrado combina com o que o exiva disse?
  local dx, dy = q.x - r.p.x, r.p.y - q.y
  local d = math.max(math.abs(dx), math.abs(dy))
  if d < r.min * 0.85 - (folga or 0) or d > r.max * 1.15 then return false end
  if not r.g then return true end
  local a = math.deg(math.atan2(dy, dx)) - r.g
  a = math.abs((a + 180) % 360 - 180)
  return a <= 22.5 + 4 + math.deg(math.atan2(12, math.max(12, d)))
end
local function andarBate(r, q) -- perto o exiva tambem diz o andar
  if not r.dz then return true end
  return r.dz == 0 and q.z == r.p.z or r.dz < 0 and q.z < r.p.z or r.dz > 0 and q.z > r.p.z
end
local function combina(l) -- quanto da hunt combina com todas as leituras recentes (0 a 1)
  local n, ok = 0, 0
  for i = 1, #l, math.max(1, math.floor(#l / 25)) do
    n = n + 1
    local serve = true
    for _, r in ipairs(leituras) do if now - r.t < 240000 and not (bate(r, l[i]) and andarBate(r, l[i])) then serve = false break end end
    if serve then ok = ok + 1 end
  end
  return n > 0 and ok / n or 0
end
local function noTemploDele() -- as leituras tambem combinam com ele parado na cidade?
  local r = ultima(15000)
  return r ~= nil and perto(r.p, TEMPLO) < 60 and r.max <= 110
end
local escolherLugar
escolherLugar = function(semCortar) -- devolve a hunt, ou nil e a hunt forte demais em que ele parece estar
  local melhor, nota
  for nome, l in pairs(pontos) do
    if (descartadas[nome] or 0) < now then
      local c = combina(l)
      if c > 0 then
        local m = cfg.medidas[nome]
        local s = c + (nome == indoPara and 0.15 or 0) + (m and m.motivo == "ok" and 0.1 or 0) -- hunt boa tem mais gente
        if not nota or s > nota then melhor, nota = nome, s end
      end
    end
  end
  if not melhor and #leituras > 1 and not semCortar then table.remove(leituras, 1) return escolherLugar() end -- ele mudou de lugar: a leitura mais velha ja nao vale
  if melhor and not Pala.podeHunt(melhor) then return nil, melhor end
  return melhor
end

-- ---------------------------------------------------------------- comecar e acabar
local function mudar(f, t) if fase == "rastrear" and f ~= fase and CaveBot.isOn() then CaveBot.setOff() end if fase ~= f then desdeFase = now anota("fase " .. tostring(f) .. ": " .. tostring(t)) end fase, status = f, t or status end
local function comecar(nome, teste)
  nome = nome:gsub("^%s+", ""):gsub("%s+$", "")
  if #nome < 2 then return Pala.aviso("Escreva o nome do player para cacar.") end
  if Pala.meuChar(nome) and not teste then return Pala.aviso("Esse char e seu.") end
  if Pala.protegido(nome) and not teste then return Pala.aviso(nome .. " e seu aliado. Tire ele da lista antes de cacar.", "perigo") end
  if Pala.medindo() then Pala.medirParar("fui cacar player") end
  if Pala.bossando() then Pala.bossParar("fui cacar player") end
  cfg.caca = { teste = teste, nome = nome, ate = os.time() + cfg.cacaMin * 60, tinha = Pala.cacando() or cfg.querCacar == true, volta = storage._configs.cavebot_configs.selected }
  cfg.cacaNome = nome
  if Pala.ignorado(nome) then Pala.voltarABater(nome) end
  leituras, descartadas, indoPara, exivaEm, offline, pontos, filaPontos = {}, {}, nil, -1e9, nil, {}, nil
  mudar("ler", "procurando com exiva")
  Pala.aviso("CACANDO " .. nome:upper() .. "!", "perigo")
  playSound("/sounds/Player_Attack.ogg")
end
-- O QUE FAZER DEPOIS DA CACA. Antes era um agendamento de uma vez so: se a briga ainda estivesse rolando naquele instante, ele desistia e o char
-- ficava parado para sempre (26/12 18:52). Agora fica guardado e acontece assim que a briga acabar
local retorno = nil -- { t, hunt = ainda estou nela: so religa, parar = so voltar ao templo }
function Pala.cacaRetomando() return retorno ~= nil end
function Pala.cacaSemRetorno() retorno = nil end -- PARAR
macro(200, function()
  local r = retorno
  if not r then return end
  if cfg.caca or Pala.naveMC() or hppercent() <= 0 or Pala.cacando() then retorno = nil return end
  if now < r.t or Pala.revidando() then return end
  retorno = nil
  if r.parar then return Pala.voltarTemplo("fim da caca", "parar") end
  if r.hunt and not Pala.noTemplo() and Pala.huntAqui() == r.hunt then
    CaveBot.setOn() TargetBot.setOn()
    if CaveBot.gotoNextWaypointInRange() == false then Pala.voltarTemplo("fim da caca", "cave") end
  elseif Pala.noTemplo() then Pala.iniciarIda("fim da caca")
  else Pala.voltarTemplo("fim da caca", "cave") end
end)
local function acabar(motivo, tipo)
  local c = cfg.caca
  if not c then return end
  anota("fim: " .. motivo)
  Pala.aviso("Caca a " .. c.nome .. ": " .. motivo .. ".", tipo)
  local ativa = fase ~= nil and fase ~= "espreita"
  cfg.caca, indoPara, leituras = nil, nil, {}
  fase, status = nil, ""
  if chaseAntes then chaseAntes = nil g_game.setChaseMode(1) end
  if Pala.donoDoPasso() == "caca" then Pala.pararPassos() end
  if not c.tinha then cfg.querCacar = false Pala.cancelarIda() Pala.largarVolta() end
  if ativa and c.soc and not c.tinha and hppercent() > 0 and not Pala.noTemplo() then -- fui ajudar parado: volto para o templo e continuo parado
    if c.volta and cfg.rotas[c.volta] then CaveBot.setCurrentProfile(c.volta) end
    CaveBot.setOff()
    retorno = { t = now + 1500, parar = true }
    return
  end
  if not ativa or not c.tinha or hppercent() <= 0 then return end
  if c.volta and cfg.rotas[c.volta] then CaveBot.setCurrentProfile(c.volta) CaveBot.setOff() end
  Pala.cancelarIda()
  if c.soc and c.volta and not Pala.noTemplo() and Pala.huntAqui() == c.volta then -- acabou antes de eu sair da minha hunt: continua nela
    Pala.largarVolta()
    retorno = { t = now + 600, hunt = c.volta }
    return
  end
  if Pala.noTemplo() then Pala.iniciarIda("fim da caca") else retorno = { t = now + 1500 } end
end
local function mandar(nome) -- clicado num MC: quem executa e o lider
  pcall(function() g_resources.writeFileContents(ARQ, json.encode({ nome = nome, id = os.time() .. "_" .. math.random(1, 99999), hora = os.time(), de = EU, nave = Pala.naveNumero() })) end)
end
function Pala.cacarTeste(nome) comecar(nome, true) end -- procura um char seu, sem atacar
function Pala.cacarPlayer(nome)
  if Pala.naveMC() then mandar(nome or "") return Pala.aviso("Avisei o lider: cacar " .. tostring(nome) .. ".") end
  comecar(nome or "")
end
function Pala.pararCaca(motivo)
  if Pala.naveMC() then return mandar(nil) end
  if not motivo then Pala.parouCaveEm = now end
  acabar(motivo or "parada por voce", "ok")
end
local vistoArq
do local ok, o = pcall(function() return json.decode(g_resources.readFileContents(ARQ)) end) vistoArq = ok and type(o) == "table" and o.id or "-" end
macro(700, function()
  if Pala.naveMC() or not g_resources.fileExists(ARQ) then return end
  local ok, o = pcall(function() return json.decode(g_resources.readFileContents(ARQ)) end)
  if not ok or type(o) ~= "table" or o.id == vistoArq then return end
  vistoArq = o.id
  if os.time() - (o.hora or 0) > 20 or not Pala.daNave(o.de) or o.nave ~= Pala.naveNumero() then return end -- de um MC da outra nave: quem vai e o lider dele
  if o.nome then comecar(o.nome) else acabar("parada por voce", "ok") end
end)

-- morreu na nossa mao
if Pala.abateu then
  local antes = Pala.abateu
  Pala.abateu = function(c, ...)
    local n = c:getName()
    local r = antes(c, ...)
    if alvo() and n:lower() == alvo():lower() then schedule(200, function() acabar(n .. " MORREU", "ok") end) end
    return r
  end
end

-- ---------------------------------------------------------------- dentro da hunt
local escadaRuim, zAntes, ultimaEscada = {}, nil, nil
local function chaveDe(q) return q.x .. "," .. q.y .. "," .. q.z end
local function andar(q, prec, raio) return Pala.liso(q, { prec = prec, fixo = true, raio = raio or 60, dono = "caca" }) end
local esperaDesde, esperou = nil, -1e9
local rumo, rumoEm, varreu = nil, -1e9, {}
local escadasVistas, escadasEm, escadasZ = {}, -1e9, nil
local function escadas()
  local p = pos()
  if escadasZ == p.z and now - escadasEm < 6000 then return escadasVistas end
  escadasVistas, escadasEm, escadasZ = {}, now, p.z
  for x = -45, 45 do for y = -45, 45 do
    local q = { x = p.x + x, y = p.y + y, z = p.z }
    local cor = g_map.getMinimapColor(q)
    if cor >= 210 and cor <= 213 then table.insert(escadasVistas, q) end
  end end
  return escadasVistas
end
-- os pontos da cave viram um mapa: cada um liga no seguinte e nos que ficam do lado (a volta costuma passar duas vezes no mesmo lugar).
-- caminhos(l, i): de quantos sqm e o caminho do ponto i ate cada outro, e por onde passa
local function caminhos(l, i)
  local n = #l
  if not l.viz then
    l.viz, l.cam, l.corta = {}, {}, {}
    for a = 1, n do
      local v, q = {}, l[a]
      for b = 1, n do
        if a ~= b then
          local d = perto(q, l[b])
          if b == a % n + 1 or a == b % n + 1 then table.insert(v, { b, math.max(1, math.min(30, d)) })
          elseif d <= 6 then table.insert(v, { b, d + 2 }) end
        end
      end
      l.viz[a] = v
    end
  end
  local c = l.cam[i]
  if c and now - c.t < 5000 then return c end
  c = { t = now, d = { [i] = 0 }, de = {} }
  local feito = {}
  for _ = 1, n do
    local a
    for k, d in pairs(c.d) do if not feito[k] and (not a or d < c.d[a]) then a = k end end
    if not a then break end
    feito[a] = true
    for _, v in ipairs(l.viz[a]) do
      local d = c.d[a] + v[2] + ((l.corta[a * 1000 + v[1]] or 0) > now and 400 or 0)
      if not c.d[v[1]] or d < c.d[v[1]] then c.d[v[1]], c.de[v[1]] = d, a end
    end
  end
  l.cam[i] = c
  return c
end
local function maisPerto(l)
  local p, i = pos(), nil
  for k, q in ipairs(l) do if q.z == p.z and (not i or perto(p, q) < perto(p, l[i])) then i = k end end
  return i
end
local function pelaCave(l, alvoI) -- anda pelos pontos da cave ate o ponto alvoI, pelo caminho mais curto
  local i = maisPerto(l)
  if not i then return false end
  local de, k, lista = caminhos(l, i).de, alvoI, {}
  while k and k ~= i and #lista < #l do table.insert(lista, 1, k) k = de[k] end
  local ir = lista[1]
  if not ir then return false end
  local p = pos()
  for n = 2, 4 do -- mira um pouco a frente, para nao frear em cada ponto
    local q = lista[n] and l[lista[n]]
    if q and q.z == p.z and perto(p, l[ir]) <= 5 then ir = lista[n] else break end
  end
  if l[ir].z == p.z and andar(l[ir], 1, 24) then return true end
  if perto(p, l[i]) > 1 and andar(l[i], 1, 24) then return true end
  l.corta[i * 1000 + lista[1]], l.cam = now + 30000, {} -- tem parede ali: procura outra volta
  return false
end
-- onde ele deve estar: o ponto da hunt que combina com mais leituras recentes, feitas de lugares diferentes.
-- Ponto que ja apareceu na minha tela sem ele nao conta
local function melhorPonto(l)
  local p, melhor, nota = pos(), nil, nil
  local rs, eu = {}, maisPerto(l)
  if not eu then return end
  local daqui, dele = caminhos(l, eu).d, rumo and rumo.i and l[rumo.i] and caminhos(l, rumo.i).d
  for _, r in ipairs(leituras) do
    local idade = now - r.t
    if idade < 30000 then table.insert(rs, { r = r.min < 50 and r or { p = r.p, g = r.g, min = 0, max = 1e9 }, w = 1.2 - idade / 30000 }) end
  end
  for k, q in ipairs(l) do
    if q.z == p.z and perto(p, q) > 2 and now - (varreu[chaveDe(q)] or -1e9) > 15000 then
      local n = 0
      for _, x in ipairs(rs) do if bate(x.r, q, 4) then n = n + x.w end end
      if n > 0 then
        n = n - (daqui[k] or 900) / 400 -- na duvida o mais perto andando
        if dele then n = n - math.min(150, dele[k] or 150) / 200 end -- e nao fica trocando de lado
        if not nota or n > nota then melhor, nota = k, n end
      end
    end
  end
  return melhor
end
-- a cave sabe onde troca de andar: vai por la, em vez da escada mais perto
local passagemRuim, noPeDela = {}, nil
local function pelaEscada(dz)
  local nome = indoPara or Pala.huntAqui() or ""
  local l, p = pontos[nome] or {}, pos()
  local i = maisPerto(l)
  if not i then return false end
  local d, k, kb = caminhos(l, i).d, nil, nil
  for a = 1, #l do
    for _, b in ipairs({ a % #l + 1, (a - 2) % #l + 1 }) do
      local x, y = l[a], l[b]
      if x.z == p.z and (y.z - p.z) * dz > 0 and math.max(math.abs(x.x - y.x), math.abs(x.y - y.y)) <= 12 and (passagemRuim[chaveDe(x)] or 0) < now and (not k or (d[a] or 900) < (d[k] or 900)) then k, kb = a, b end
    end
  end
  if not k then return false end
  if perto(p, l[k]) > 7 then noPeDela = nil return pelaCave(l, k) or pelaCave(l, k) end
  noPeDela = noPeDela or now
  if now - noPeDela > 12000 then passagemRuim[chaveDe(l[k])], noPeDela = now + 60000, nil return false end
  local q
  for _, e in ipairs(escadas()) do
    if not Pala.ehPortal(e) and (escadaRuim[chaveDe(e)] or 0) < now and perto(e, l[k]) <= 9 and (not q or perto(e, { x = l[kb].x, y = l[kb].y, z = e.z }) < perto(q, { x = l[kb].x, y = l[kb].y, z = q.z })) then q = e end
  end
  if not q then return perto(p, l[k]) > 1 and andar(l[k], 1, 24) or false end
  if not ultimaEscada or chaveDe(ultimaEscada.q) ~= chaveDe(q) then ultimaEscada = { q = q, dz = dz, t = now } end
  if andar(q, 0, 30) then return true end
  escadaRuim[chaveDe(q)] = now + 15000
  return false
end
local function trocarAndar(r)
  if pelaEscada(r.dz) then return true end
  local p, melhor, nota = pos(), nil, nil
  for _, q in ipairs(escadas()) do
    if (escadaRuim[chaveDe(q)] or 0) < now and not Pala.ehPortal(q) then -- o portal de saida da hunt tem a cor de escada: pisava nele e ia parar na sala dos teleportes
      local n = perto(p, q) + (r.g and not bate({ p = p, g = r.g, min = 0, max = 1e9 }, q) and 25 or 0)
      if not nota or n < nota then melhor, nota = q, n end
    end
  end
  if not melhor then return false end
  if not ultimaEscada or chaveDe(ultimaEscada.q) ~= chaveDe(melhor) then ultimaEscada = { q = melhor, dz = r.dz, t = now } end
  if now - ultimaEscada.t > 12000 or not andar(melhor, 0, 80) then escadaRuim[chaveDe(melhor)] = now + 60000 end
  return true
end
-- SEI ONDE A BRIGA E (m). Escolhe a escada mais perto DELA, nao de mim: na dragon lord ele descia na primeira que via, caia num buraco fechado
-- a 94 quadrados da briga e ficava parado la. Sem caminho ate ela neste andar: sai pela escada mais perto e nao entra mais naquela
local chegueiPor, semCaminho = nil, {}
local pertoDele = { t = -1e9, l = {} }
local function plano(a, b) return math.max(math.abs(a.x - b.x), math.abs(a.y - b.y)) end
local function marcarRuim(q, ms)
  if not q then return end
  for x = -2, 2 do for y = -2, 2 do escadaRuim[q.x + x .. "," .. q.y + y .. "," .. q.z] = now + ms end end
end
local function escadasJunto(m, z) -- as da tela grande em volta dele, no meu andar
  if pertoDele.z ~= z or now - pertoDele.t > 6000 or plano(pertoDele, m) > 12 then
    pertoDele = { t = now, x = m.x, y = m.y, z = z, l = {} }
    for x = -32, 32 do for y = -32, 32 do
      local q = { x = m.x + x, y = m.y + y, z = z }
      local cor = g_map.getMinimapColor(q)
      if cor >= 210 and cor <= 213 then table.insert(pertoDele.l, q) end
    end end
  end
  return pertoDele.l
end
local naEscada = nil
local function escadaPara(m, sair)
  local p = pos()
  for _ = 1, 3 do
    local melhor, nota
    for _, l in ipairs({ escadas(), not sair and escadasJunto(m, p.z) or {} }) do
      for _, q in ipairs(l) do
        if (escadaRuim[chaveDe(q)] or 0) < now and not Pala.ehPortal(q) then
          local n = sair and perto(p, q) or plano(q, m) + perto(p, q) * 0.4
          if not nota or n < nota then melhor, nota = q, n end
        end
      end
    end
    if not melhor then return false end
    local k = chaveDe(melhor)
    if not ultimaEscada or chaveDe(ultimaEscada.q) ~= k then ultimaEscada = { q = melhor, dz = not sair and (m.z > p.z and 1 or -1) or nil, t = now, ate = now + 8000 + perto(p, melhor) * 500 } end
    if perto(p, melhor) == 0 then -- em cima dela e nao troquei de andar: nao e esta
      naEscada = naEscada or now
      if now - naEscada < 700 then return true end
      naEscada, escadaRuim[k] = nil, now + 60000
    else
      naEscada = nil
      if now < (ultimaEscada.ate or 0) and andar(melhor, 0, 200) then return true end
      escadaRuim[k] = now + 30000
    end
  end
  return false
end
local function direto(m)
  local p = pos()
  local k = math.floor(m.x / 4) .. "," .. math.floor(m.y / 4) .. "," .. m.z .. "|" .. math.floor(p.x / 8) .. "," .. math.floor(p.y / 8)
  if (semCaminho[k] or 0) > now then return false end
  if andar(m, 2, 200) then return true end
  semCaminho[k] = now + 4000
  return false
end
local paradoP, paradoT = nil, now
local partir
local function rastrear()
  local p = pos()
  if not paradoP or perto(paradoP, p) > 0 or now - paradoT > 60000 then paradoP, paradoT = p, now end
  if now - paradoT > 40000 and indoPara and not isInPz() then -- nada deu certo daqui: comeca de novo pela entrada
    paradoP = nil
    anota("parado 40 s em " .. chaveDe(p) .. ": entrando de novo")
    if cfg.caca.reforco then return partir(indoPara) end
    indoPara = nil
    return mudar("ler", "sem caminho, procurando de novo")
  end
  if zAntes and zAntes ~= p.z then -- troquei de andar: era para o lado certo?
    chegueiPor, naEscada = ultimaEscada and ultimaEscada.q, nil
    if ultimaEscada and ultimaEscada.ate and ultimaEscada.dz and (p.z - zAntes) * ultimaEscada.dz < 0 then marcarRuim(ultimaEscada.q, 120000)
    elseif ultimaEscada and ultimaEscada.dz and (p.z - zAntes) * ultimaEscada.dz < 0 then for _, q in ipairs(escadas()) do if perto(p, q) <= 2 then escadaRuim[chaveDe(q)] = nil end end end
    rumo, ultimaEscada, exivaEm = nil, nil, math.min(exivaEm, now - 1500)
  end
  zAntes = p.z
  -- ajudando a nave: ela esta vendo o PK, entao vou direto, sem exiva
  local m = cfg.caca.reforco and Pala.reforcoPista()
  if m and m.z == p.z then
    status = "indo ajudar a nave"
    if CaveBot.isOn() then CaveBot.setOff() end
    Pala.correrDireto(m)
    if perto(p, m) <= 14 and andar(m, 2, 30) then return end
    if direto(m) then return end
    local l, k, kd = pontos[indoPara or Pala.huntAqui() or ""] or {}, nil, nil
    for i, q in ipairs(l) do if q.z == m.z and (not kd or perto(q, m) < kd) then k, kd = i, perto(q, m) end end
    if k and perto(p, l[k]) > 2 and pelaCave(l, k) then return end
    if perto(p, m) > 4 and (chegueiPor or not k) and not Pala.donoDoPasso() then
      marcarRuim(chegueiPor, 120000)
      if escadaPara(m, true) then status = "sem caminho por aqui, saindo" return end
    end
  elseif m and plano(m, p) <= 150 and (escadaPara(m) or trocarAndar({ dz = m.z > p.z and 1 or -1 })) then
    status = "indo ajudar a nave, no outro andar"
    Pala.correrDireto(ultimaEscada and ultimaEscada.q or m) -- bicho fechando a passagem: abre caminho
    if CaveBot.isOn() then CaveBot.setOff() end
    return
  end
  perguntar(2300)
  -- a nave vai junta: alguem ficou para tras, espera um pouco (3 s; 10 s se ficou bem longe) e so volta a esperar 6 s depois
  local longe = 0
  for _, s in ipairs(Pala.naveEstados()) do if s.pos and (s.hp or 0) > 0 and not s.pz then longe = math.max(longe, perto(p, s.pos)) end end
  if longe <= 9 then if esperaDesde then esperaDesde, esperou = nil, now end
  elseif now - esperou > 6000 then
    esperaDesde = esperaDesde or now
    if now - esperaDesde < (longe > 15 and 10000 or 3000) then
      if CaveBot.isOn() then CaveBot.delay(400) end
      if Pala.donoDoPasso() then Pala.pararPassos() end
      Pala.correrDireto(nil, true)
      status = "esperando a nave"
      return
    end
    esperaDesde, esperou = nil, now
  end
  if now - paradoT > 7000 and chegueiPor and not isInPz() then -- cai num lugar fechado
    marcarRuim(chegueiPor, 120000)
    if escadaPara(p, true) then status = "sem caminho por aqui, saindo" return end
  end
  Pala.correrDireto(rumo and rumo.q)
  -- 60 s no rastro e nada (outro andar, volta grande): 25 s andando pelo caminho da propria cave, que passa por tudo, e depois rastro de novo
  local ronda = (now - desdeFase) % 85000 > 60000 and indoPara ~= nil and indoPara == storage._configs.cavebot_configs.selected
  if ronda ~= CaveBot.isOn() then
    if ronda then CaveBot.setOn() CaveBot.gotoNextWaypointInRange() else CaveBot.setOff() Pala.pararPassos() end
  end
  local r = ultima(25000) -- sem resposta nova, segue andando pela ultima
  if not r then return end
  local aqui = pontos[indoPara or Pala.huntAqui() or ""] or {}
  local daqui = r.min < 50 -- "longe" ainda pode ser a outra ponta desta mesma hunt
  if not daqui then for _, q in ipairs(aqui) do if bate(r, q) then daqui = true break end end end
  if not daqui and (not cfg.caca.soc or Pala.socorroPodeGuardar()) then -- nao esta nesta hunt
    if now - desdeFase > 4000 and r.t > desdeFase then
      if cfg.caca.soc then return Pala.cacaGuarda(true) end -- fugiu para outro lugar: espero ele voltar, nao saio atras
      if indoPara then descartadas[indoPara] = now + 240000 end
      anota("nao esta em " .. tostring(indoPara))
      indoPara = nil
      if Pala.donoDoPasso() == "caca" then Pala.pararPassos() end
      return mudar("ler", "nao esta aqui, procurando outra hunt")
    end
    return
  end
  -- outra hunt que eu conheco fica bem em cima ou embaixo desta, sem escada entre elas
  if r.dz and r.dz ~= 0 and r.t > desdeFase and combina(aqui) == 0 then
    local outra = escolherLugar(true)
    if outra and outra ~= indoPara and cfg.caca.soc and Pala.socorroPodeGuardar() then return Pala.cacaGuarda(true) end
    if outra and outra ~= indoPara and not cfg.caca.soc then
      if indoPara then descartadas[indoPara] = now + 240000 end
      CaveBot.setOff()
      return mudar("ler", "esta em " .. Pala.nomeDaHunt(outra))
    end
  end
  if not ronda and r.dz and r.dz ~= 0 and r.p.z == p.z and trocarAndar(r) then status = (r.dz < 0 and "andar de cima" or "andar de baixo") return end
  if ronda then status = "varrendo a hunt" return end
  -- mesmo andar: vai para onde as leituras se cruzam
  for _, q in ipairs(aqui) do if q.z == p.z and math.abs(q.x - p.x) <= 6 and math.abs(q.y - p.y) <= 4 then varreu[chaveDe(q)] = now end end
  if not rumo or rumo.r ~= r or perto(p, rumo.q) <= 2 or now - rumoEm > 9000 then
    local k = melhorPonto(aqui)
    local q = k and aqui[k]
    if not q and r.g then -- fora dos pontos conhecidos: em linha reta
      local g = math.rad(r.g)
      for _, d in ipairs({ 14, 9, 6 }) do
        local o = { x = math.floor(p.x + math.cos(g) * d + 0.5), y = math.floor(p.y - math.sin(g) * d + 0.5), z = p.z }
        if findPath(p, o, 40, { ignoreNonPathable = true, precision = 3, ignoreCreatures = true, allowUnseen = true }) then q = o break end
      end
    end
    if not q then
      if not rumo then return end
    elseif not rumo or rumo.i ~= k or not k then rumo, rumoEm = { q = q, i = k, r = r }, now
    else rumo.r, rumoEm = r, now end
  end
  status = "perto, seguindo o rastro"
  local reto = not rumo.i or perto(p, rumo.q) <= 12
  if reto and (not rumo.semReta or now - rumo.semReta > 3000) then
    if andar(rumo.q, 2, 24) then rumo.semReta = nil return end
    rumo.semReta = now
  end
  if rumo.i and (pelaCave(aqui, rumo.i) or pelaCave(aqui, rumo.i)) then return end
  varreu[chaveDe(rumo.q)] = now
  rumo = nil
end

-- a ida chegou na hunt: em vez de cacar monstro, procura o player
function Pala.cacaChegou()
  if not Pala.cacaAtiva() or fase ~= "ir" then return false end
  TargetBot.setOff()
  CaveBot.setOff()
  exivaEm = -1e9
  mudar("rastrear", "na hunt, procurando")
  return true
end
local viagens, viagemEm = 0, -1e9
partir = function(nome)
  viagens, viagemEm = viagens + 1, now
  if indoPara ~= nome then anota("indo para " .. nome) end
  indoPara, mudouEm = nome, now
  Pala.aviso(alvo() .. " parece estar em " .. Pala.nomeDaHunt(nome) .. ".", "perigo")
  if Pala.indo() and Pala.mudarIda(nome) then return mudar("ir", "indo para " .. Pala.nomeDaHunt(nome)) end
  Pala.cancelarIda()
  CaveBot.setCurrentProfile(nome)
  CaveBot.setOff()
  mudar("ir", "indo para " .. Pala.nomeDaHunt(nome))
  if Pala.noTemplo() then Pala.iniciarIda("cacando " .. alvo(), true) else Pala.voltarTemplo("cacando " .. alvo(), "cave") end
end
-- a nave esta brigando com ele em tal hunt: nao precisa procurar com exiva
function Pala.cacaNoLocal() -- caca que VOCE mandou, e ja cheguei perto dele: hora de chamar os outros PCs
  local c = cfg.caca
  if alvo() and not c.reforco and not c.teste and fase == "rastrear" and not isInPz() and Pala.cacaPertoDele() then return c.nome end
end
function Pala.cacarReforco(nome, hunt, manda) -- manda: voce abriu PK, nao e o limite de mortes que segura
  if not manda and Pala.limiteNega(nome) then return false end
  local antes = cfg.cacaNome
  comecar(nome)
  if not cfg.caca or cfg.caca.nome ~= nome then return false end
  cfg.caca.reforco, cfg.cacaNome, cfg.caca.manda = true, antes, manda and true or nil
  if Pala.huntAqui() == hunt and not Pala.noTemplo() and not isInPz() then
    indoPara = hunt
    Pala.cancelarIda()
    CaveBot.setOff() TargetBot.setOff()
    mudar("rastrear", "indo ajudar a nave")
  else partir(hunt) end
  return true
end
local function espreitar(t)
  status = t
  if fase == "espreita" then return end
  local c = cfg.caca
  Pala.aviso(alvo() .. ": " .. t .. ". Continuo a hunt e olho de novo a cada 20 s.")
  mudar("espreita", t)
  indoPara = nil
  if not c.tinha then cfg.querCacar = false return end
  if Pala.noTemplo() and Pala.viagem() == "caca" then Pala.largarVolta() end -- a volta ja chegou: libera para sair de novo
  if Pala.noTemplo() then
    if not Pala.cacando() then
      if c.volta and cfg.rotas[c.volta] then CaveBot.setCurrentProfile(c.volta) CaveBot.setOff() end
      Pala.iniciarIda("espera da caca")
    end
  elseif Pala.huntAqui() == storage._configs.cavebot_configs.selected then
    if not Pala.cacando() then CaveBot.setOn() TargetBot.setOn() CaveBot.gotoNextWaypointInRange() end
  elseif not Pala.cacando() then Pala.voltarTemplo("espera da caca", "cave") end
end

function Pala.cacaRastreando() return fase == "rastrear" or fase == "ler" or fase == "espreita" end
function Pala.cacaPertoDele() local r = ultima(8000) return r ~= nil and r.max <= 110 end
function Pala.cacaGuarda(on)
  if not alvo() or on == (fase == "guarda") then return end
  if Pala.donoDoPasso() == "caca" then Pala.pararPassos() end
  CaveBot.setOff()
  if on then mudar("guarda", "DE GUARDA na entrada") else TargetBot.setOff() exivaEm = -1e9 mudar("rastrear", "indo ajudar a nave") end
end
local function guardar()
  status = "DE GUARDA na entrada: " .. alvo() .. " pode voltar"
  if Pala.revidando() then Pala.socorroViu() return mudar("rastrear", "NA TELA, atacando") end
  if CaveBot.isOn() then CaveBot.setOff() end
  if not isInPz() then
    if TargetBot.isOff() then TargetBot.setOn() end
    return Pala.recuar()
  end
  if TargetBot.isOn() then TargetBot.setOff() end
  local c = getPlayerByName(alvo())
  local q = c and c:getHealthPercent() > 0 and c:getPosition()
  local e = q and Pala.chegadaPerto()
  if e and q.z == posz() and perto(q, e) >= 5 and (Pala.comCaveira(c) or Pala.podeSemCaveira(alvo())) then -- apareceu fora da PZ: em cima dele
    Pala.socorroViu()
    mudar("rastrear", "NA TELA")
    Pala.liso(q, { prec = 1, max = 10, dono = "caca" })
  end
end

-- FORA DA HUNT: pisei num portal, fui empurrado ou segui ele para fora. Procurar com exiva daqui nao leva a nada: ele ficava repetindo exiva na
-- sala dos teleportes, e depois "de guarda" la mesmo, com a outra nave apanhando
local foraEm
local function longeDela(nome)
  local p, r, m = pos(), cfg.rotas[nome], 1e9
  local function ver(x, y) m = math.min(m, math.max(math.abs(x - p.x), math.abs(y - p.y))) end
  local f = type(r) == "table" and r[#r]
  if f then ver(f.nx or f.x, f.ny or f.y) end
  for _, q in ipairs(pontos[nome] or {}) do ver(q.x, q.y) end
  return m < 1e9 and m > 150
end
local function voltarParaEla()
  local r = ultima(8000)
  if (fase ~= "rastrear" and fase ~= "guarda") or not indoPara or Pala.revidando() or Pala.voltando() or Pala.indo() or Pala.noTemplo() or not longeDela(indoPara)
    or r and r.max <= 110 then foraEm = nil return false end -- perto dele: continua atras, seja onde for
  foraEm = foraEm or now
  if now - foraEm < 1200 then return false end
  foraEm = nil
  anota("fora de " .. indoPara .. ", em " .. posx() .. "," .. posy() .. "," .. posz() .. ": voltando para la")
  if Pala.donoDoPasso() == "caca" then Pala.pararPassos() end
  if CaveBot.isOn() then CaveBot.setOff() end
  if cfg.caca.reforco then partir(indoPara) else indoPara = nil mudar("ler", "sai da hunt, procurando de novo") end
  return true
end

local vivoAntes, seguindo = true, false
local herdado = type(cfg.caca) == "table" and cfg.caca.soc == true -- o client recarregou no meio de um socorro
macro(100, function()
  local nome = alvo()
  if not nome or Pala.naveMC() then return end
  if hppercent() <= 0 then
    if vivoAntes then vivoAntes = false acabar("morri na caca", "perigo") end
    return
  end
  vivoAntes = true
  if os.time() > (cfg.caca.ate or 0) then return acabar("passou o tempo de " .. cfg.cacaMin .. " min", "perigo") end
  if herdado and not cfg.caca.soc then herdado = false end
  if herdado then
    herdado = false -- recarreguei no meio de um socorro: volta para a minha hunt. Se a briga continua, chamam de novo
    local v = cfg.caca.volta
    cfg.caca = nil
    if v and cfg.rotas[v] then CaveBot.setCurrentProfile(v) CaveBot.setOff() end
    if not Pala.cacando() then if Pala.noTemplo() then Pala.iniciarIda("fim da caca") else Pala.voltarTemplo("fim da caca", "cave") end end
    return
  end
  if not fase then mudar("ler", "retomando") end
  -- revidei em OUTRO player no meio da viagem e a fase virou "rastrear": ele chegava no templo e ficava la, "de guarda", com a nave atacada sozinha
  if (fase == "rastrear" or fase == "guarda") and cfg.caca.reforco and indoPara and not Pala.revidando() and Pala.viagem() ~= "stamina" then
    if Pala.viagem() == "cave" then return mudar("ir", "indo para " .. Pala.nomeDaHunt(indoPara)) end
    if Pala.noTemplo() and not Pala.voltando() and now - mudouEm > 3000 then return partir(indoPara) end
  end
  if voltarParaEla() then return end
  if fase == "guarda" then seguindo = false return guardar() end
  if Pala.viagem() == "stamina" or Pala.viagem() == "cofre" or Pala.comprandoStamina() then desdeFase, status = now, "comprando stamina antes" return end
  local pronto = filaPontos and #filaPontos == 0 or carregar()

  -- na tela
  local c = getPlayerByName(nome)
  local q = c and c:getHealthPercent() > 0 and c:getPosition()
  if Pala.revidando() then seguindo = false status = "NA TELA, atacando" if fase ~= "rastrear" then mudar("rastrear", status) end return end
  if q and q.z == posz() and not isInPz() then
    if Pala.voltando() or Pala.indo() then -- cruzou com ele no caminho
      if Pala.podeSemCaveira(nome) or Pala.comCaveira(c) then Pala.cancelarIda() Pala.largarVolta() mudar("rastrear", "NA TELA") end
      return
    end
    if not Pala.comCaveira(c) and not Pala.podeSemCaveira(nome) then
      if fase == "espreita" then return end
      if CaveBot.isOn() then CaveBot.setOff() end
      if cfg.caca.teste then anota("TESTE: achei em " .. q.x .. "," .. q.y .. "," .. q.z .. ", eu em " .. posx() .. "," .. posy() .. "," .. posz()) return acabar("achei (teste)", "ok") end
      if not seguindo then seguindo = true Pala.aviso(nome .. " esta SEM caveira: so vou seguir. Para bater assim, ligue Bater sem caveira.", "perigo") end
      status = "sem caveira: so seguindo"
      if fase ~= "rastrear" then mudar("rastrear", status) end
      return Pala.liso(q, { prec = 2, max = 10, dono = "caca" })
    end
    if fase == "espreita" then mudar("rastrear", "NA TELA") end
    return -- o revide pega daqui
  end
  seguindo = false
  if offline then
    if cfg.caca.soc then offline = nil if fase ~= "ir" and Pala.socorroPodeGuardar() then Pala.cacaGuarda(true) end return end
    if fase == "rastrear" or fase == "ir" or fase == "ler" then espreitar("fora do ar") end
    if now - offline > 20000 then perguntar(20000) end
    return
  end
  if not pronto then return end

  if fase == "rastrear" then return rastrear() end
  if fase == "espreita" then
    perguntar(20000)
    local r = ultima(3000)
    if not r then return end
    if r.max <= 110 and not Pala.noTemplo() and not isInPz() then -- veio para perto de mim
      indoPara = Pala.huntAqui()
      CaveBot.setOff() TargetBot.setOff()
      return mudar("rastrear", "esta perto daqui")
    end
    local nova = escolherLugar()
    if nova and now - viagemEm > math.min(180000, viagens * 25000) and (perto(r.p, TEMPLO) <= 60 or not bate(r, TEMPLO) or now - desdeFase > 60000) then return partir(nova) end -- na direcao da cidade: pode estar la, espera um pouco
    return
  end
  if fase == "ir" then
    -- na sala dos teleportes o exiva sai de outro ponto do mapa: cruza com o do templo e corrige a hunt antes de entrar
    if not cfg.caca.reforco and Pala.indo() and posz() == 6 and math.abs(posy() - 1836) <= 6 and posx() > 1980 and posx() < 2180 then
      perguntar(2300)
      local r = ultima(2500)
      if r and r.t > mudouEm and r.p.z == 6 then
        local nova = escolherLugar()
        if nova and nova ~= indoPara then partir(nova) end
        mudouEm = now
      end
    end
    if not Pala.indo() and not Pala.voltando() and now - desdeFase > 6000 then -- a viagem caiu no meio
      if Pala.huntAqui() == indoPara and not Pala.noTemplo() then return mudar("rastrear", "na hunt, procurando") end
      if now - mudouEm > 8000 then local n = indoPara indoPara = nil if n then return partir(n) end end
    end
    return
  end
  -- ler: descobrir para onde ir
  if Pala.voltando() and not Pala.noTemplo() then desdeFase = now return end
  perguntar(2300)
  local r = ultima(5000)
  if not r then if now - desdeFase > 20000 then espreitar("o exiva nao respondeu") end return end
  local daqui = r.max <= 110
  if not daqui and r.max <= 290 and not Pala.noTemplo() then -- "longe" ainda pode ser a outra ponta desta mesma hunt
    for _, q in ipairs(pontos[Pala.huntAqui() or ""] or {}) do if bate(r, q) then daqui = true break end end
  end
  if daqui and not Pala.noTemplo() and not isInPz() and (descartadas[Pala.huntAqui() or ""] or 0) < now then
    indoPara = Pala.huntAqui()
    Pala.cancelarIda()
    if CaveBot.isOn() then CaveBot.setOff() end
    TargetBot.setOff()
    return mudar("rastrear", "esta nesta hunt")
  end
  if noTemploDele() then return espreitar("esta no templo ou na cidade") end
  if not Pala.noTemplo() then -- uma leitura do templo separa muito mais
    if Pala.voltando() or Pala.indo() then return end
    CaveBot.setOff()
    indoPara = nil
    return Pala.voltarTemplo("cacando " .. nome, "caca")
  end
  if perto(r.p, TEMPLO) > 60 then return end -- espera a leitura feita daqui
  if bate(r, SALA) and r.max <= 290 and now - desdeFase < 15000 then status = "na sala dos teleportes, vendo onde entra" return end
  local lugar, perigosa = escolherLugar()
  if lugar then return partir(lugar) end
  espreitar(perigosa and "esta em " .. Pala.nomeDaHunt(perigosa) .. ", forte demais para nos" or "num lugar que eu nao conheco (" .. tostring(r.texto):match("is (.-)%.?$") .. ")")
end)

-- ---------------------------------------------------------------- painel
Pala.titulo("Cacar player", true)
local campo = UI.TextEdit(cfg.cacaNome, function(_, t) cfg.cacaNome = t end)
campo:setTooltip("Nome do player")
Pala.pecasUI["c:cacaNome"] = campo
local bCacar = Pala.botao("CACAR PLAYER", function() if Pala.cacaInfo() then Pala.pararCaca() else Pala.cacarPlayer(cfg.cacaNome) end end)
bCacar:setTooltip("Exiva, descobre a hunt, a nave vai ate la e ataca. Clique de novo para parar")
Pala.switch("cacaSemCaveira", "Bater sem caveira", "Desligado: sem caveira ele so segue o player. Ligado: ataca mesmo assim e voce pega caveira branca, e matar assim conta para a red")
Pala.switch("setaExiva", "Setas do exiva no mapa", "Todo exiva mostra setas saindo do seu char para o lado do player. Vermelho perto, laranja longe, azul muito longe")
Pala.slider("cacaMin", "Desistir depois de %d min", 5, 120)
local quadro = Pala.texto("", "#a9a9b5")
quadro:setHeight(30)
macro(300, function()
  local n, sit = Pala.cacaInfo()
  local t = n and "PARAR CACA" or "CACAR PLAYER"
  if bCacar:getText() ~= t then bCacar:setText(t) bCacar:setColor(n and "#ffc4bb" or Pala.cor("#e9d7a6")) end
  local s = n and n .. "\n" .. sit or "Escreva o nome e clique"
  if quadro:getText() ~= s then quadro:setText(s) quadro:setColor(n and "#ff9a8a" or "#a9a9b5") end
end)
