-- ENERGY RING: um clique. TROCA sozinho: poe na hora do perigo, tira quando a vida volta (com dois aneis, troca um pelo outro).
-- Numeros de agente_ring/r5_* (27/12): maior tempo vivo na simulacao e, no empate, menos tempo no dedo. Com o anel o dano sai da MANA.
-- a: poe com HP <= a%, se a mana estiver em b% ou mais. c: tira com HP >= c%. d: tira com mana <= d%, para sobrar mana para a cura
-- k (magos): tem 2560 de vida e um golpe de player tira ate 2800, trocar so pela vida mata (44% menos tempo vivo). Entao poe tambem quando a vida nao
--   aguenta k vezes o maior golpe dos ultimos "mem" ms, e so tira quando aguenta. Contra bicho o golpe e pequeno e o anel quase nao sai da BP;
--   contra player forte ele fica, porque precisa. A mana nunca tira o anel do mago: sem ele a vida acaba antes
-- ini: comeco de briga com player, ainda nao sei o tamanho do golpe: ja entra com o anel
local MAGO = { pvp = { mago = true, a = 80, b = 0, c = 90, d = -1, k = 2, mem = 20000, ini = 2000 }, hunt = { mago = true, a = 60, b = 0, c = 90, d = -1, k = 1.2, mem = 8000, ini = 0 } }
Pala.ERING = {
  EK = { pvp = { a = 50, b = 30, c = 75, d = 15 } },
  RP = { pvp = { a = 80, b = 10, c = 90, d = 5 } },
  ED = MAGO, MS = MAGO,
}
for _, v in pairs(Pala.ERING) do v.hunt = v.hunt or v.pvp v.mago = v.pvp.mago end
local GUARDADO, NO_DEDO = 3051, 3088 -- o id muda quando veste
if cfg.eRing == nil then cfg.eRing = false end
if cfg.eRingHunt == nil then cfg.eRingHunt = false end -- tambem contra bicho
-- cfg.eRingMeu = fui eu que pus; cfg.eRingAntes = anel que estava no dedo. Ficam salvos: se o client cair com o anel, ele sai no proximo login

local voo = nil -- pedido no ar: { quer, t, n = tentativas }
local posEm, tirouEm, lutaEm, avisoEm, esperaAte = -1e9, -1e9, -1e9, -1e9, 0
local volta = 0
local anotei, segura, contouSegura = -1e9, nil, -1e9
if not cfg.eRingV2 then cfg.eRingV2, cfg.eRingHunt = true, true end -- pedido: trocar em todos, e ver acontecer tambem em hunt e boss
local media, estado, inicio, soltei = 1, "", -1e9, false

local function noDedo() local i = getInventoryItem(SlotFinger) return i and i:getId() or 0 end
function Pala.eRingNoDedo() local id = noDedo() return id == GUARDADO or id == NO_DEDO end
function Pala.eRingTexto() return estado end
function Pala.eRingLento() return media > 2.5 end
local function espera() return math.max(250, math.min(700, (Pala.eco or 150) * 2 + 100)) end
local function avisar(t) if now - avisoEm > 60000 then avisoEm = now Pala.aviso(t, "perigo") end end

local function lugarVazio() -- BP minha, aberta e com espaco. O lugar logo depois do ultimo item e sempre vazio (em cima de uma BP o anel entraria nela)
  for _, c in pairs(getContainers()) do
    local bp = c:getContainerItem()
    if bp and bp:isPickupable() and c:getItemsCount() < c:getCapacity() then return c:getSlotPosition(c:getItemsCount()) end
  end
end
-- BP CHEIA: a troca direta e recusada ("You cannot put more objects in this container"), mesmo saindo um anel dela. Ai vai em dois passos: guarda o do dedo
-- em outra BP com lugar e, no pedido seguinte, veste o outro. Foi o que prendeu o energy no dedo do druid em 27/12
local function semEspaco(it)
  local ok, cheia = pcall(function()
    local p = it:getPosition()
    local c = p.x == 65535 and p.y >= 64 and getContainers()[p.y - 64]
    return c and c:getItemsCount() >= c:getCapacity()
  end)
  return ok and cheia == true
end
local function guardarODoDedo()
  local i, p = getInventoryItem(SlotFinger), lugarVazio()
  if not i or not p then return false end
  g_game.move(i, p, 1)
  return true
end
local function por()
  local i = findItem(GUARDADO)
  if not i then return false end
  if noDedo() ~= 0 and semEspaco(i) then return guardarODoDedo() end
  moveToSlot(i, SlotFinger, 1)
  return true
end
-- O OUTRO ANEL: quem tem dois fica trocando um pelo outro. Vale o que estava no dedo; senao o "Normal" da aba Util; senao um que ja vi no seu dedo;
-- senao qualquer anel que o client reconheca nas BPs abertas
if type(cfg.eRingOutros) ~= "table" then cfg.eRingOutros = {} end
local function ehAnel(it)
  if not it then return false end
  local ok, s = pcall(function() return it:getClothSlot() end)
  return ok and s == SlotFinger
end
local outroEm, outroId = -1e9, nil
-- o servidor recusou vestir o outro (level, vocacao...): por 10 min guardo o energy na BP em vez de insistir na troca. 27/12: o druid ficou preso com o energy
-- no dedo por causa disto, e cada pedido recusado ainda atrasava a potion
local recusado, resposta, usei = {}, nil, nil
local function achar(id) id = tonumber(id) or 0 return (recusado[id] or 0) < now and findItem(id) or nil end
onTextMessage(function(_, t) if voo and now - voo.t < 700 and not t:find("^[Yy]ou lose") and not t:find("^[Yy]ou gain") and not t:find("[Ll]oot") and not t:find("[Uu]sing") and not t:find("^%+") then resposta = t:sub(1, 90) end end)
-- 30/12: aneis novos do servidor mudam de id quando vao para o dedo e nao estao na tabela do vBot: o bot guardava o id do dedo e depois nao achava o anel na BP.
-- Agora ele ve qual item apareceu na BP quando o energy subiu. nave/aneis.json: { ["id no dedo"] = id na BP }, vale para todos os chars deste PC
local ARQ_ANEL = "/bot/" .. modules.game_bot.contentsPanel.config:getCurrentOption().text .. "/nave/aneis.json"
local aneis, aneisEm = {}, -1e9
local function lerAneis()
  if now - aneisEm > 15000 then
    aneisEm = now
    local ok, t = pcall(function() return g_resources.fileExists(ARQ_ANEL) and json.decode(g_resources.readFileContents(ARQ_ANEL)) end)
    if ok and type(t) == "table" then aneis = t end
  end
  return aneis
end
local function naBp(id) return tonumber(lerAneis()[tostring(id)]) or getInactiveItemId(id) end
local function guardarPar(dedo, bp)
  aneisEm = -1e9
  local t = lerAneis()
  if t[tostring(dedo)] == bp then return end
  t[tostring(dedo)] = bp
  pcall(function() g_resources.writeFileContents(ARQ_ANEL, json.encode(t)) end)
  Pala.arquivo("ring.txt", "outro anel: no dedo e " .. dedo .. ", na BP e " .. bp)
end
local function contar() -- quantos de cada item nas BPs abertas
  local l = {}
  for _, c in pairs(getContainers()) do
    local bp = c:getContainerItem()
    if bp and bp:isPickupable() then for _, x in ipairs(c:getItems()) do local id = x:getId() l[id] = (l[id] or 0) + x:getCount() end end
  end
  return l
end
local foto = nil -- { dedo = id que estava no dedo, l = contagem antes, t }
macro(150, function() -- o energy subiu: o item novo na BP e o anel que saiu do dedo
  if not foto then return end
  if now - foto.t > 3000 then foto = nil return end
  if not Pala.eRingNoDedo() then return end
  local id, n = nil, 0
  for k, q in pairs(contar()) do if k ~= GUARDADO and q == (foto.l[k] or 0) + 1 and (k == foto.dedo or k == getInactiveItemId(foto.dedo) or ehAnel(findItem(k) or false)) then id, n = k, n + 1 end end
  if n ~= 1 then return end
  guardarPar(foto.dedo, id)
  cfg.eRingAntes, cfg.eRingOutros[tostring(id)], foto = id, true, nil
end)
local vesteEm = -1e9
macro(1000, function() -- o que voce usa no dedo fica sabido. Cacando com o dedo vazio e esse anel na BP: veste
  local d = noDedo()
  if d ~= 0 and d ~= GUARDADO and d ~= NO_DEDO then
    local id = naBp(d)
    if not cfg.eRingOutros[tostring(id)] then cfg.eRingOutros[tostring(id)] = true Pala.arquivo("ring.txt", "anel no dedo: " .. d) end
    if not lerAneis()[tostring(d)] then guardarPar(d, id) end
    return
  end
  if d ~= 0 or not cfg.eRing or voo or cfg.eRingAntes or now < esperaAte or now - vesteEm < 5000 or hppercent() <= 0 or isInPz() or not Pala.alvo() or Pala.emPvp or Pala.revidando() then return end
  for k, b in pairs(lerAneis()) do
    local i = achar(tonumber(b)) or achar(tonumber(k))
    if i then
      vesteEm = now
      volta = volta + 1
      if volta > 4 then volta, recusado[i:getId()] = 0, now + 600000 return end
      return moveToSlot(i, SlotFinger, 1)
    end
  end
end)
local function outroAnel()
  local i = cfg.eRingAntes and achar(cfg.eRingAntes)
  if i then return i end
  if (tonumber(cfg.ringNormal) or 0) > 100 and cfg.ringNormal ~= GUARDADO then i = achar(cfg.ringNormal) if i then return i end end
  for id in pairs(cfg.eRingOutros) do i = achar(id) if i then return i end end
  if now - outroEm > 3000 then
    outroEm, outroId = now, nil
    for _, c in pairs(getContainers()) do
      local bp = c:getContainerItem()
      if bp and bp:isPickupable() then for _, x in ipairs(c:getItems()) do local id = x:getId() if id ~= GUARDADO and id ~= NO_DEDO and not outroId and (recusado[id] or 0) < now and ehAnel(x) then outroId = id end end end
    end
  end
  return outroId and achar(outroId) or nil
end
local function tirar() -- com o outro anel: um movimento so troca os dois. Sem ele: guarda na BP
  local velho = outroAnel()
  if velho and semEspaco(velho) and lugarVazio() then cfg.eRingAntes, volta = velho:getId(), 0 return guardarODoDedo() end -- o outro sobe logo em seguida
  usei = velho and velho:getId() or nil
  if velho then moveToSlot(velho, SlotFinger, 1) return true end
  return guardarODoDedo()
end

local pvpEm = nil
local function regra() -- com player vale a de PvP, ate 10 s depois; boss tambem bate forte
  local V = Pala.ERING[cfg.voc]
  if not V then return end
  return (Pala.emPvp or Pala.revidando() or pvpEm and now - pvpEm < 10000 or Pala.bossando()) and V.pvp or V.hunt
end
local function brigando()
  local fica = Pala.ERING[cfg.voc] and Pala.ERING[cfg.voc].mago and (Pala.emPvp or Pala.revidando() or pvpEm and now - pvpEm < 10000)
  if isInPz() then return fica and now - lutaEm < 10000 or false end
  local folga = fica and 10000 or 3000 -- o alvo some e volta. No mago tirar o anel e ficar sem escudo: espera mais
  if Pala.emPvp or Pala.revidando() then pvpEm = now end
  if Pala.emPvp or Pala.revidando() or cfg.eRingHunt and Pala.alvo() ~= nil then
    if now - lutaEm >= folga then inicio = now end
    lutaEm = now
  end
  return now - lutaEm < folga
end
function Pala.eRingEmVezDeUtamo() -- a cura.lua pergunta antes de cada utamo
  local L = regra()
  if not cfg.eRing or not L or not L.mago or not brigando() then return false end
  if Pala.eRingNoDedo() or soltei or voo and voo.quer and voo.n < 4 then return true end -- soltei: tirei de proposito para recuperar mana, ele volta em um instante
  return findItem(GUARDADO) ~= nil and now - inicio < 1500 and now >= esperaAte -- esta indo para o dedo
end

-- maior dano em 400 ms, na memoria da regra (8 s na hunt, 20 s com player). O dano vem da mensagem do servidor ("You lose 805 mana due to an attack
-- by"): antes contava a queda da mana, e a mana das MINHAS magias parecia golpe. O anel do druid nao saia do dedo nem com a vida cheia
local golpes, vidas, qi, vidaAntes, maior, maiorEm, porMsg = {}, {}, 0, nil, 0, -1e9, -1e9
onTextMessage(function(_, t)
  local n = t:match("^[Yy]ou lose (%d+) %a+ due to an attack")
  if n then porMsg = now golpes[#golpes + 1] = { t = now, n = tonumber(n) } end
end)
local function medirGolpe(mem)
  local h = hp()
  qi = qi % 8 + 1
  vidas[qi] = math.max(0, (vidaAntes or h) - h)
  vidaAntes = h
  local a, b = 0, 0
  for k = 1, 8 do a = a + (vidas[k] or 0) end
  while golpes[1] and now - golpes[1].t > 400 do table.remove(golpes, 1) end
  for _, g in ipairs(golpes) do b = b + g.n end
  local q = math.max(a, b)
  if q > maior or now - maiorEm > mem then maior, maiorEm = q, now end
end
local function decide(tem, L) -- quero o anel no dedo?
  local h, m = hppercent(), manapercent()
  if not brigando() then return false, "esperando briga" end
  local perigo = L.k ~= nil and hp() < L.k * maior
  if L.ini and L.ini > 0 and now - inicio < L.ini then return true, "comeco da briga" end
  if not tem then return (h <= L.a or perigo) and m >= L.b, m < L.b and "mana baixa: sem anel" or "pronto" end
  if m <= L.d then return false, "mana acabou" end
  return not (h >= L.c and not perigo and now - posEm >= 400), "SEGURANDO na mana"
end

function Pala.ringTick()
  if hppercent() <= 0 then voo, lutaEm, soltei = nil, -1e9, false return end
  local L = regra()
  medirGolpe(L and L.mem or 8000)
  local tem = Pala.eRingNoDedo()
  if voo then
    if tem == voo.quer then -- chegou
      media = media * 0.7 + voo.n * 0.3
      if not tem or now - anotei > 1500 then -- prova de que trocou: com que vida e mana, e em quanto tempo
        anotei = now
        Pala.arquivo("ring.txt", (tem and "PUS" or "TIREI") .. " em " .. now - voo.t .. " ms (" .. voo.n .. " pedido) " .. (tem and "" or "ficou " .. math.floor((now - posEm) / 100) / 10 .. " s no dedo ") .. "hp " .. hppercent() .. " mp " .. manapercent() .. (Pala.emPvp and " PvP" or " bicho"))
      end
      if tem then posEm, cfg.eRingMeu = now, true else
        tirouEm, cfg.eRingMeu = now, false
        if noDedo() ~= 0 then cfg.eRingAntes = nil end
      end
      voo = nil
    elseif now - voo.t < espera() then return end -- ainda no ar: nao clica de novo
  elseif cfg.eRingMeu and not tem then cfg.eRingMeu, inicio = false, now end -- quebrou, caiu na morte ou voce tirou
  if not L then return end

  if not cfg.eRing and not cfg.eRingMeu and not cfg.eRingAntes then voo, estado = nil, "" return end
  local quer, por_que = false, "desligado"
  if cfg.eRing then quer, por_que = decide(tem, L) end
  soltei = L.mago and cfg.eRing and not quer and brigando() or false
  if tem and not quer and not cfg.eRingMeu and not brigando() then quer = true end -- voce mesmo vestiu: fora de briga nao mexo
  estado = por_que

  if now < esperaAte then return end
  if quer and not tem and not findItem(GUARDADO) then -- acabou, ou esta em BP fechada
    quer, estado = false, "SEM ENERGY RING na BP aberta"
    avisar("Energy ring: nenhum nas BPs abertas.")
  end
  if tem and quer and brigando() and hppercent() >= L.c then -- vida cheia e o anel no dedo: anota por que, para dar para conferir depois
    segura = segura or now
    if now - segura > 15000 and now - contouSegura > 60000 then
      contouSegura = now
      Pala.arquivo("ring.txt", "SEGURANDO com hp " .. hppercent() .. " mp " .. manapercent() .. ": maior golpe " .. maior .. ", vida " .. hp() .. (L == Pala.ERING[cfg.voc].pvp and ", regra de PvP" or ", regra de hunt"))
    end
  else segura = nil end
  if quer == tem then
    voo = nil
    -- o anel quebrou no meio: o de antes volta para o dedo
    if not tem and cfg.eRingAntes then
      if noDedo() ~= 0 then cfg.eRingAntes, volta = nil, 0
      elseif findItem(cfg.eRingAntes) then
        volta = volta + 1
        if volta > 4 then volta, recusado[tonumber(cfg.eRingAntes) or 0] = 0, now + 600000 end
        local i = achar(cfg.eRingAntes)
        if i then moveToSlot(i, SlotFinger, 1) end
        esperaAte = now + 700
      elseif not brigando() then cfg.eRingAntes = nil end
    end
    return
  end
  if voo and voo.quer ~= quer then voo = nil end
  local n = voo and voo.n + 1 or 1
  if not quer and n == 5 and usei then
    recusado[usei] = now + 600000
    Pala.arquivo("ring.txt", "o servidor nao deixa vestir o outro anel (" .. usei .. "): " .. tostring(resposta or "sem resposta") .. ". Guardo o energy na BP")
    n = 1
  end
  if quer and not tem and n == 1 and noDedo() ~= 0 then
    cfg.eRingAntes = naBp(noDedo())
    foto = { dedo = noDedo(), l = contar(), t = now }
    cfg.eRingOutros[tostring(cfg.eRingAntes)] = true -- fica sabido: depois de morrer ou relogar ainda sei qual e o outro
  end
  local foi = false
  if quer then foi = por() else foi = tirar() end
  if not foi then
    voo, esperaAte = nil, now + 1000
    estado = "BP cheia: anel fica no dedo"
    if now - contouSegura > 60000 then contouSegura = now Pala.arquivo("ring.txt", quer and "nao achei o energy ring para por" or "sem lugar na BP para tirar o anel") end
    avisar("Energy ring: sem lugar vazio na BP para guardar o anel.")
    return
  end
  voo = { quer = quer, t = now, n = n }
  if n >= 4 then Pala.semPocao = now + espera() + 100 end -- 3 pedidos perdidos: a potion pode estar tomando a vez. Segura uma (com vida critica a cura.lua nao espera)
  if n == 12 then Pala.arquivo("ring.txt", "12 pedidos para " .. (quer and "por" or "tirar") .. " e nada mudou. No dedo " .. noDedo() .. ", outro " .. tostring(cfg.eRingAntes) .. (cfg.eRingAntes and findItem(cfg.eRingAntes) and " na BP" or " nao esta nas BPs")) end
  if n >= 12 then voo, esperaAte, media = nil, now + 3000, math.min(6, media * 0.7 + 3.6) avisar("Energy ring: o servidor nao aceita a troca.") end
end

macro(50, Pala.ringTick)

-- anel no fim da carga: so avisa com tempo de comprar
local avisoFalta, procuro = -1e9, false
schedule(20000, function() if cfg.eRing then Pala.arquivo("ring.txt", "carregou: " .. itemAmount(GUARDADO) .. " energy ring nas BPs abertas") end end)
macro(5000, function()
  if not cfg.eRing or Pala.eRingNoDedo() or findItem(GUARDADO) or now - avisoFalta < 1800000 then return end
  procuro = true
end)
macro(300, function() -- esta numa BP fechada: abre todas ate achar, e deixa aberta a que tem o anel
  if not procuro then return end
  if not cfg.eRing or findItem(GUARDADO) or Pala.eRingNoDedo() then procuro = false return Pala.bpsFim("ring") end
  if Pala.emPvp or Pala.revidando() or Pala.bpsOcupado("ring") then return end
  local r = Pala.bpsBusca("ring", function(c) for _, x in ipairs(c:getItems()) do if x:getId() == GUARDADO then return true end end end, { manter = 14 })
  if r == "procurando" then return end
  procuro = false
  Pala.bpsFim("ring")
  if r == "achei" then return end
  avisoFalta, avisoEm = now, now
  Pala.aviso("Energy Ring ligado, mas nao tem nenhum nas suas BPs. Compre alguns.", "perigo")
  Pala.arquivo("piloto.txt", "energy ring: nenhum nas BPs (" .. r .. ")")
end)

Pala.usarAba("PVP")
Pala.titulo("Energy Ring", true)
Pala.switch("eRing", "Energy Ring", "Um clique: na briga com player poe e tira o anel na melhor porcentagem da sua vocacao. Druid e Sorcerer: entra no lugar do utamo e sai quando da para recuperar mana. Acabou a briga, volta o anel de antes")
Pala.switch("eRingHunt", "Energy Ring na hunt", "Ligado: troca tambem contra bicho e boss, nao so contra player. Cada anel dura 10 min no dedo")
local quadro = Pala.texto("", "#a9a9b5")
macro(300, function()
  local t = cfg.eRing and estado or ""
  if quadro:getText() ~= t then quadro:setText(t) end
end)
