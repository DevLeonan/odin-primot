-- TEMA: troca as cores de tudo AO VIVO (sem recarregar o bot, a cura nao para).
-- As cores do codigo sao escritas em dourado; aqui elas viram as do tema atual.
local MATIZ = { aco = "aco", rubi = 4, safira = 210, esmeralda = 150, ametista = 275 } -- dourado nao gira
local ORDEM = { "dourado", "aco", "rubi", "safira", "esmeralda", "ametista" }
-- tinta das janelas do client (as imagens de img/skin sao neutras)
local TINTAS = { dourado = { 255, 200, 90 }, rubi = { 255, 86, 72 }, safira = { 96, 168, 255 }, esmeralda = { 92, 226, 140 }, ametista = { 192, 122, 255 }, aco = { 198, 216, 238 } }

local BASE = { "ffd97a", "6e5522", "8a6a2a", "2b2212", "3d3019", "1f1b14", "3a2f1a", "57431c", "d9a83a", "c9b27a", "e9d7a6", "ffe3a0", "7a5c1e", "ffe9b8" }
local mapa, daBase = {}, {}
for _, hex in ipairs(BASE) do daBase["#" .. hex] = true end

local function girar(hex, matiz)
  local r, g, b = tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255
  local v, m = math.max(r, g, b), math.min(r, g, b)
  if matiz == "aco" then return string.format("%02x%02x%02x", math.floor(v * 204), math.floor(v * 230), math.floor(v * 255)) end
  local s = v > 0 and (v - m) / v or 0
  local h = matiz / 60
  local i, f = math.floor(h) % 6, h - math.floor(h)
  local p, q, t = v * (1 - s), v * (1 - s * f), v * (1 - s * (1 - f))
  local c = ({ [0] = { v, t, p }, { q, v, p }, { p, v, t }, { p, q, v }, { t, p, v }, { v, p, q } })[i]
  return string.format("%02x%02x%02x", math.floor(c[1] * 255), math.floor(c[2] * 255), math.floor(c[3] * 255))
end
local function montar(nome)
  Pala.temaAtual = nome
  for _, hex in ipairs(BASE) do mapa["#" .. hex] = "#" .. (MATIZ[nome] and girar(hex, MATIZ[nome]) or hex) end
end

function Pala.cor(hex) return mapa[hex] or hex end
function Pala.tingir(otml) return (otml:gsub("#%x%x%x%x%x%x", mapa)) end

Pala.img = configDir .. "/img/"
local COLORIDAS = { painel = true, painel_min = true, brilho = true, faixa = true, sessao = true, faisca = true }
function Pala.i(arquivo)
  if COLORIDAS[arquivo] and Pala.temaAtual ~= "dourado" then return Pala.img .. arquivo .. "_" .. Pala.temaAtual end
  return Pala.img .. arquivo
end

-- cada situacao tem o seu tema; o da hunt e o que voce escolheu
function Pala.temaDaCena(cena)
  return cena == "PVP" and "rubi" or cena == "AFK" and (cfg.tema == "safira" and "ametista" or "safira") or TINTAS[cfg.tema] and cfg.tema or "dourado"
end

-- ---------------------------------------------------------------- pecas que acompanham o tema
local vivos, pecas = {}, {}
function Pala.vivo(f) -- roda agora e a cada troca de tema
  table.insert(vivos, f)
  f()
end

local PINTAR = {
  ["color"] = function(w, c) w:setColor(c) end,
  ["background-color"] = function(w, c) w:setBackgroundColor(c) end,
  ["border-color"] = function(w, c) w:setBorderColor(c) end,
}
local ESTILOS = {
  TyrSecao = { ["background-color"] = "#2b2212", ["border-color"] = "#6e5522", color = "#ffd97a" },
  TyrBotao = { ["background-color"] = "#1f1b14", ["border-color"] = "#6e5522", color = "#e9d7a6" },
}
-- le o desenho (OTML) e anota quais pecas usam as cores do tema
local function anotar(otml, raiz)
  local pilha, pular = { { ind = -1 } }, nil
  for linha in (otml .. "\n"):gmatch("(.-)\n") do
    local esp, txt = linha:match("^(%s*)(%S.-)%s*$")
    if txt then
      local ind = #esp
      if pular and ind > pular then
        -- dentro de um estado ($hover...): ignora
      else
        pular = nil
        if txt:sub(1, 1) == "$" then pular = ind
        elseif txt:match("^%u%w*$") then
          while pilha[#pilha].ind >= ind do table.remove(pilha) end
          local pai = pilha[#pilha]
          local w
          if not pai.w then w = raiz
          else
            pai.n = (pai.n or 0) + 1
            w = pai.w:getChildren()[pai.n]
          end
          if not w then return end
          table.insert(pilha, { ind = ind, w = w })
          for prop, hex in pairs(ESTILOS[txt] or {}) do table.insert(pecas, { w = w, prop = prop, hex = hex }) end
        else
          local prop, hex = txt:match("^([%w%-]+):%s*(#%x%x%x%x%x%x)$")
          local w = pilha[#pilha].w
          if w and PINTAR[prop] and daBase[hex] then table.insert(pecas, { w = w, prop = prop, hex = hex }) end
        end
      end
    end
  end
end
local base = setupUI
setupUI = function(otml, parent)
  local w = base(Pala.tingir(otml), parent)
  if w then pcall(anotar, otml, w) end
  return w
end

local function pintarPecas(soVisiveis)
  for i = #pecas, 1, -1 do
    local p = pecas[i]
    if p.w:isDestroyed() then table.remove(pecas, i)
    elseif not p.w.tyrSolto and not p.w:isHovered() and (not soVisiveis or p.w:isVisible()) then PINTAR[p.prop](p.w, mapa[p.hex]) end
  end
end

local inicial = Pala.temaDaCena(cfg.modo)
montar(inicial)
function Pala.definirTema(nome)
  if nome == Pala.temaAtual or not TINTAS[nome] then return end
  montar(nome)
  for _, f in ipairs(vivos) do pcall(f) end
  pintarPecas(false)
end
-- depois de passar o mouse, a peca volta para a cor com que nasceu; aqui ela recebe a do tema
macro(1500, function() if Pala.temaAtual ~= inicial then pintarPecas(true) end end).palaTrava = true

-- ---------------------------------------------------------------- tinta das janelas: desliza de uma cor para a outra
local de, para, inicio, DURA = TINTAS[inicial], TINTAS[inicial], 0, 900
function Pala.tinta()
  local f = math.min(1, (now - inicio) / DURA)
  f = f * f * (3 - 2 * f)
  local c = {}
  for i = 1, 3 do c[i] = de[i] + (para[i] - de[i]) * f end
  return c, f < 1
end
function Pala.tintaHex(brilho)
  local c = Pala.tinta()
  brilho = brilho or 1
  return string.format("#%02x%02x%02x", math.min(255, math.floor(c[1] * brilho)), math.min(255, math.floor(c[2] * brilho)), math.min(255, math.floor(c[3] * brilho)))
end
function Pala.deslizarTinta(nome)
  de = Pala.tinta()
  para, inicio = TINTAS[nome], now
end

function Pala.trocarTema()
  for i, nome in ipairs(ORDEM) do
    if nome == cfg.tema or i == #ORDEM then
      cfg.tema = ORDEM[i % #ORDEM + 1]
      cfg.temas[cfg.voc] = cfg.tema
      break
    end
  end
  Pala.aviso("Tema da hunt: " .. cfg.tema, "ok")
  if Pala.aplicarCena then Pala.aplicarCena(true) end
end
