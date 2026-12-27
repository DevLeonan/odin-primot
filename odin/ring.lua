-- ENERGY RING: um clique. Poe e tira o anel sozinho na porcentagem que mais segurou na simulacao (agente_ring/sim.c), para cada vocacao.
-- Com o anel o dano sai da MANA. So vale a pena enquanto a mana sobra: no Paladin sobra muita, no Knight quase nada, e o mago ja tem o utamo.
-- a: poe com HP <= a%, se a mana estiver em b% ou mais. c: tira com HP >= c%. d: tira com mana <= d%, para sobrar mana para a cura
-- escudo: mago. So poe quando o escudo de mana caiu; refaz o utamo com o anel no dedo e tira
Pala.ERING = {
  EK = { a = 40, b = 30, c = 80, d = 20 },
  RP = { a = 75, b = 10, c = 88, d = 3 },
  ED = { escudo = true, b = 5, c = 85, d = 0 },
  MS = { escudo = true, b = 5, c = 85, d = 0 },
}
-- servidor que perde ou atrasa muito a troca (potion e anel na mesma fila): no Paladin compensa por uma vez so e ficar ate o fim da briga
local FIRME = { a = 101, b = 5, c = 999, d = 0 }
local GUARDADO, NO_DEDO = 3051, 3088 -- o id muda quando veste
if cfg.eRing == nil then cfg.eRing = false end
if cfg.eRingHunt == nil then cfg.eRingHunt = false end -- tambem contra bicho
-- cfg.eRingMeu = fui eu que pus; cfg.eRingAntes = anel que estava no dedo. Ficam salvos: se o client cair com o anel, ele sai no proximo login

local voo = nil -- pedido no ar: { quer, t, n = tentativas }
local posEm, tirouEm, lutaEm, avisoEm, esperaAte = -1e9, -1e9, -1e9, -1e9, 0
local media, utamoEm, soAnel, estado = 1, -1e9, false, ""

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
  if isInPz() then return false end
  if Pala.emPvp or Pala.revidando() or cfg.eRingHunt and Pala.alvo() ~= nil then lutaEm = now end
  return now - lutaEm < 3000 -- 3 s de folga: o alvo some e volta
end

local function decide(tem, L) -- quero o anel no dedo?
  local h, m = hppercent(), manapercent()
  if not brigando() then soAnel = false return false, "esperando briga" end
  if L.escudo then
    if not tem then
      if hasManaShield() then return false, "utamo segurando" end
      if now - tirouEm < 1500 and now - utamoEm < 150000 then soAnel = true end -- tirei o anel e o utamo sumiu junto: neste servidor um apaga o outro
      return m >= L.b, "sem escudo"
    end
    if soAnel or now - utamoEm > 150000 then return true, "sem utamo: anel segurando" end
    return not (h >= L.c and now - posEm > 1000 and now - utamoEm > 400), "utamo voltou"
  end
  if not tem then return h <= L.a and m >= L.b, m < L.b and "mana baixa: sem anel" or "pronto" end
  if m <= L.d then return false, "mana acabou" end
  return not (h >= L.c and now - posEm >= 400), "SEGURANDO na mana"
end

function Pala.ringTick()
  if hppercent() <= 0 then voo, lutaEm = nil, -1e9 return end
  local tem = Pala.eRingNoDedo()
  if voo then
    if tem == voo.quer then -- chegou
      media = media * 0.7 + voo.n * 0.3
      if tem then posEm, cfg.eRingMeu = now, true else
        tirouEm, cfg.eRingMeu = now, false
        if noDedo() ~= 0 then cfg.eRingAntes = nil end
      end
      voo = nil
    elseif now - voo.t < espera() then return end -- ainda no ar: nao clica de novo
  elseif cfg.eRingMeu and not tem then cfg.eRingMeu = false end -- quebrou, caiu na morte ou voce tirou
  local L = Pala.ERING[cfg.voc]
  if not L then return end
  if cfg.voc == "RP" and Pala.eRingLento() then L = FIRME end

  if not cfg.eRing and not cfg.eRingMeu and not cfg.eRingAntes then voo, estado = nil, "" return end
  local quer, por_que = false, "desligado"
  if cfg.eRing then quer, por_que = decide(tem, L) end
  if tem and not quer and not cfg.eRingMeu and not brigando() then quer = true end -- voce mesmo vestiu: fora de briga nao mexo
  estado = por_que
  -- mago com o anel: o icone de escudo ja esta aceso por causa dele e a cura nao refaz o utamo. Refaz aqui
  if tem and L.escudo and cfg.eRing and cfg.utamo and not soAnel and now - utamoEm > 150000 and manapercent() >= 15 and brigando() then Pala.cast("utamo vita") end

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

onTalk(function(nome, _, _, t) if nome == player:getName() and t:lower() == "utamo vita" then utamoEm = now end end)
macro(50, Pala.ringTick)

-- anel no fim da carga: so avisa com tempo de comprar
local avisoFalta, procuro = -1e9, false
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
Pala.switch("eRing", "Energy Ring", "Um clique: na briga com player poe e tira o anel na melhor porcentagem da sua vocacao. Acabou a briga, volta o anel de antes")
Pala.switch("eRingHunt", "Energy Ring na hunt", "Usa tambem contra bicho. Gasta o anel")
local quadro = Pala.texto("", "#a9a9b5")
macro(300, function()
  local t = cfg.eRing and estado or ""
  if quadro:getText() ~= t then quadro:setText(t) end
end)
