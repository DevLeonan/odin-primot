-- ENERGY RING: um clique. Poe e tira o anel sozinho na porcentagem que mais segurou na simulacao (agente_ring/sim.c), para cada vocacao.
-- Com o anel o dano sai da MANA. So vale a pena enquanto a mana sobra: no Paladin sobra muita, no Knight quase nada, e o mago ja tem o utamo.
-- a: poe com HP <= a%, se a mana estiver em b% ou mais. c: tira com HP >= c%. d: tira com mana <= d%, para sobrar mana para a cura
-- mago: o anel entra NO LUGAR do utamo (a cura.lua nao gasta mana nem vez com utamo na briga) e troca olhando vida, mana E o tamanho dos golpes.
-- Ele tem 2560 de vida e um golpe forte tira 2800: trocar so pela vida (80/95) mata, na simulacao durou metade. Entao:
-- tira so com HP >= c%, mana <= d% (hora de recuperar mana) e a vida aguentando k vezes o maior golpe dos ultimos 8 s
-- poe de volta com HP <= a%, ou mana >= b%, ou se veio golpe grande. Sem anel na BP, ou se o servidor recusar a troca, o utamo volta a valer
Pala.ERING = {
  EK = { a = 70, b = 30, c = 85, d = 15 },
  RP = { a = 80, b = 10, c = 90, d = 3 },
  ED = { mago = true, a = 85, b = 50, c = 97, d = 30, k = 1.7 },
  MS = { mago = true, a = 85, b = 50, c = 97, d = 30, k = 1.7 },
}
-- servidor que perde ou atrasa muito a troca (potion e anel na mesma fila): no Paladin compensa por uma vez so e ficar ate o fim da briga
local FIRME = { a = 101, b = 5, c = 999, d = 0 }
local GUARDADO, NO_DEDO = 3051, 3088 -- o id muda quando veste
if cfg.eRing == nil then cfg.eRing = false end
if cfg.eRingHunt == nil then cfg.eRingHunt = false end -- tambem contra bicho
-- cfg.eRingMeu = fui eu que pus; cfg.eRingAntes = anel que estava no dedo. Ficam salvos: se o client cair com o anel, ele sai no proximo login

local voo = nil -- pedido no ar: { quer, t, n = tentativas }
local posEm, tirouEm, lutaEm, avisoEm, esperaAte = -1e9, -1e9, -1e9, -1e9, 0
local anotei = -1e9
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
local function por()
  local i = findItem(GUARDADO)
  if not i then return false end
  moveToSlot(i, SlotFinger, 1)
  return true
end
local function tirar() -- com o anel de antes: um movimento so troca os dois. Sem ele: guarda na BP
  local velho = cfg.eRingAntes and findItem(cfg.eRingAntes)
  if velho then moveToSlot(velho, SlotFinger, 1) return true end
  local i, p = getInventoryItem(SlotFinger), lugarVazio()
  if not i or not p then return false end
  g_game.move(i, p, 1)
  return true
end

local function brigando()
  local fica = Pala.ERING[cfg.voc] and Pala.ERING[cfg.voc].mago
  if isInPz() then return fica and now - lutaEm < 10000 or false end
  local folga = fica and 10000 or 3000 -- o alvo some e volta. No mago tirar o anel e ficar sem escudo: espera mais
  if Pala.emPvp or Pala.revidando() or cfg.eRingHunt and Pala.alvo() ~= nil then
    if now - lutaEm >= folga then inicio = now end
    lutaEm = now
  end
  return now - lutaEm < folga
end
function Pala.eRingEmVezDeUtamo() -- a cura.lua pergunta antes de cada utamo
  local L = Pala.ERING[cfg.voc]
  if not cfg.eRing or not L or not L.mago or not brigando() then return false end
  if Pala.eRingNoDedo() or soltei or voo and voo.quer and voo.n < 4 then return true end -- soltei: tirei de proposito para recuperar mana, ele volta em um instante
  return findItem(GUARDADO) ~= nil and now - inicio < 1500 and now >= esperaAte -- esta indo para o dedo
end

-- maior queda de vida + mana em 400 ms, nos ultimos 8 s. Mana so conta de 300 para cima: menos que isso e magia minha
local quedas, qi, somaQ, vidaAntes, manaAntes, maior, maiorEm = {}, 0, 0, nil, nil, 0, -1e9
local function medirGolpe()
  local h, m = hp(), mana()
  local q = math.max(0, (vidaAntes or h) - h) + ((manaAntes or m) - m > 300 and manaAntes - m or 0)
  vidaAntes, manaAntes = h, m
  qi = qi % 8 + 1
  somaQ = somaQ + q - (quedas[qi] or 0)
  quedas[qi] = q
  if somaQ > maior or now - maiorEm > 8000 then maior, maiorEm = somaQ, now end
end
local function decide(tem, L) -- quero o anel no dedo?
  local h, m = hppercent(), manapercent()
  if not brigando() then return false, "esperando briga" end
  if L.mago then
    local perigo = hp() < L.k * maior
    if now - inicio < 2000 then return true, "pondo o anel" end -- comeco da briga: ainda nao sei o tamanho do golpe
    if not tem then return h <= L.a or m >= L.b or perigo, "anel fora: recuperando mana" end
    if h >= L.c and m <= L.d and not perigo and now - posEm >= 2000 then return false, "tirando: recuperar mana" end
    return true, "SEGURANDO na mana"
  end
  if not tem then return h <= L.a and m >= L.b, m < L.b and "mana baixa: sem anel" or "pronto" end
  if m <= L.d then return false, "mana acabou" end
  return not (h >= L.c and now - posEm >= 400), "SEGURANDO na mana"
end

function Pala.ringTick()
  if hppercent() <= 0 then voo, lutaEm, soltei = nil, -1e9, false return end
  medirGolpe()
  local tem = Pala.eRingNoDedo()
  if voo then
    if tem == voo.quer then -- chegou
      media = media * 0.7 + voo.n * 0.3
      if now - anotei > 1500 then -- prova de que trocou: com que vida e mana, e em quanto tempo
        anotei = now
        Pala.arquivo("ring.txt", (tem and "PUS" or "TIREI") .. " em " .. now - voo.t .. " ms (" .. voo.n .. " pedido) hp " .. hppercent() .. " mp " .. manapercent() .. (Pala.emPvp and " PvP" or " bicho"))
      end
      if tem then posEm, cfg.eRingMeu = now, true else
        tirouEm, cfg.eRingMeu = now, false
        if noDedo() ~= 0 then cfg.eRingAntes = nil end
      end
      voo = nil
    elseif now - voo.t < espera() then return end -- ainda no ar: nao clica de novo
  elseif cfg.eRingMeu and not tem then cfg.eRingMeu, inicio = false, now end -- quebrou, caiu na morte ou voce tirou
  local L = Pala.ERING[cfg.voc]
  if not L then return end
  if cfg.voc == "RP" and Pala.eRingLento() then L = FIRME end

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
  if quer == tem then
    voo = nil
    -- o anel quebrou no meio: o de antes volta para o dedo
    if not tem and cfg.eRingAntes then
      if noDedo() ~= 0 then cfg.eRingAntes = nil
      elseif findItem(cfg.eRingAntes) then moveToSlot(findItem(cfg.eRingAntes), SlotFinger, 1) esperaAte = now + 700
      elseif not brigando() then cfg.eRingAntes = nil end
    end
    return
  end
  if voo and voo.quer ~= quer then voo = nil end
  local n = voo and voo.n + 1 or 1
  if quer and not tem and n == 1 and noDedo() ~= 0 then cfg.eRingAntes = getInactiveItemId(noDedo()) end
  local foi = false
  if quer then foi = por() else foi = tirar() end
  if not foi then
    voo, esperaAte = nil, now + 1000
    estado = "BP cheia: anel fica no dedo"
    avisar("Energy ring: sem lugar vazio na BP para guardar o anel.")
    return
  end
  voo = { quer = quer, t = now, n = n }
  if n >= 4 then Pala.semPocao = now + espera() + 100 end -- 3 pedidos perdidos: a potion pode estar tomando a vez. Segura uma (com vida critica a cura.lua nao espera)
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
