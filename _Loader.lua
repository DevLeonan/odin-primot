-- ODIN - carregador (Knight, Paladin, Druid e Sorcerer)
-- Base: primot-bot (vBot oficial do servidor). Os scripts novos ficam na pasta /odin

-- bug do client Primot: dois textos de exp no mesmo quadrado ("+9.10K Exp" e "+3.70K Exp") fecham o jogo quando ele tenta somar os dois.
-- 124 = GameDontMergeAnimatedText: cada texto aparece separado e o trecho com defeito nem roda. O login zera a opcao, entao confere sempre.
local function semSomarTexto()
  pcall(function() if not g_game.getFeature(124) then g_game.enableFeature(124) end end)
end
semSomarTexto()

local configName = modules.game_bot.contentsPanel.config:getCurrentOption().text

for _, file in ipairs(g_resources.listDirectoryFiles("/bot/" .. configName .. "/vBot", true, false)) do
  local ext = file:split(".")
  ext = ext[#ext]:lower()
  if ext == "ui" or ext == "otui" then
    g_ui.importStyle(file)
  end
end

-- ---------------------------------------------------------------- um arquivo de configuracao por char
-- o client guarda tudo num arquivo so; com varios chars abertos um apagava o outro (e trocava a vocacao)
OdinChar = g_game.getCharacterName():gsub("[^%w]", "_")
OdinPasta = "/bot/" .. configName .. "/chars/" .. OdinChar
do
  if not g_resources.directoryExists("/bot/" .. configName .. "/chars") then g_resources.makeDir("/bot/" .. configName .. "/chars") end
  if not g_resources.directoryExists(OdinPasta) then g_resources.makeDir(OdinPasta) end
  local arq = OdinPasta .. "/config.json"
  local meu
  for _, f in ipairs({ arq, OdinPasta .. "/config_bak.json" }) do
    if not meu and g_resources.fileExists(f) then
      local ok, t = pcall(function() return json.decode(g_resources.readFileContents(f)) end)
      if ok and type(t) == "table" and type(t.pala) == "table" then meu = t end
    end
  end
  if meu then
    for k in pairs(storage) do storage[k] = nil end
    for k, v in pairs(meu) do storage[k] = v end
  elseif type(storage.pala) == "table" then
    -- char novo: aproveita rotas, medicoes e gostos, mas comeca parado e sem o historico do outro
    local p = storage.pala
    p.cheias, p.perigo, p.afkMortes, p.querCacar, p.afkVoltar, p.huntDeixada, p.limite, p.naveCaiu, p.morteBicho = {}, {}, {}, false, false, nil, nil, nil, nil
    p.resets, p.autoReset, p.bugmap = 0, false, false
    if type(p.expl) == "table" then p.expl.ativo = false end
    if type(p.medir) == "table" then p.medir.ativo = false end
    for _, c in pairs(storage._configs or {}) do if type(c) == "table" then c.enabled = false end end
  end

  local nome, ultimo = g_game.getCharacterName(), nil
  function OdinSalvar()
    if g_game.getCharacterName() ~= nome then return end
    local ok, texto = pcall(json.encode, storage)
    if not ok or texto == ultimo then return end
    if ultimo then g_resources.writeFileContents(OdinPasta .. "/config_bak.json", ultimo) end
    g_resources.writeFileContents(arq, texto)
    ultimo = texto
  end
  local salvarClient = saveConfig
  saveConfig = function() salvarClient() OdinSalvar() end
end

-- a vocacao e escolhida (e detectada) em odin/vocacoes.lua
local ID = { EK = { 1, "Knight" }, RP = { 3, "Paladin" }, ED = { 2, "Druid" }, MS = { 2, "Sorcerer" } }
local voc = ID[type(storage.pala) == "table" and storage.pala.voc or "RP"] or ID.RP
storage.PlayerVocation = { id = voc[1], name = voc[2], detected = true }
PlayerVocation = storage.PlayerVocation

local files = {
  "vBot/vlib",
  -- scripts novos
  "odin/nucleo", "odin/passos", "odin/vocacoes", "odin/tema", "odin/estilo", "odin/efeitos", "odin/inicio",
  "odin/cura", "odin/ataque", "odin/corrida", "odin/equipamento",
  "odin/bps", "odin/mochila", "odin/utilidades", "odin/bless", "odin/reset", "odin/relatorio", "odin/limite",
  "odin/afk", "odin/hunts", "odin/piloto", "odin/pvp", "odin/ring", "odin/rede", "odin/portas", "odin/nave", "odin/loot", "odin/explorar", "odin/atualizar", "odin/medir",
  -- modulos originais do primot-bot
  "vBot/main", "vBot/items",
  "vBot/new_cavebot_lib", "vBot/configs", "vBot/extras", "vBot/cavebot",
  "vBot/revidarPk", "vBot/alarms",
  "vBot/Conditions", "vBot/Equipper", "vBot/rataria", "vBot/venderLoots",
  "vBot/Containers", "vBot/Dropper",
  "vBot/spy_level", "vBot/supplies", "vBot/npc_talk",
  "vBot/playerlist", "vBot/new_healer", "vBot/auto_follow",
  "vBot/visual_alive", "vBot/combo_leader", "vBot/cavebot_control_panel",
  "odin/stamina", "odin/aliados", "odin/amigos", "odin/revide", "odin/contas", "odin/rivais", "odin/placar", "odin/seta", "odin/cacar", "odin/cerco", "odin/reforco", "odin/salvar", "odin/ritmo", "odin/rota", "odin/exeta", "odin/tasks", "odin/diaria", "odin/party", "odin/socorro", "odin/cofre", "odin/diario", "odin/recompensa", "odin/quest", "odin/pedir", "odin/boss",
  -- precisa ser o ultimo: coloca a trava do castle em todos os macros
  "odin/painel", "odin/cartoes", "odin/menu", "odin/tabela", "odin/client", "odin/cenas", "odin/castle", "odin/vigia", "odin/memoria",
  -- por fim, arruma as abas
  "odin/organizar",
}
-- CAIXA-PRETA: se o client fechar sozinho, chars/<Char>/abrindo.txt mostra em que parte ele estava. Aberto ha 30 s = "ok".
-- MODO SEGURO: fechou no meio de uma parte visual, ou 3 vezes logo depois de abrir: abre sem o visual (cura, ataque, hunt e PvP continuam).
-- Vale ate a proxima versao do ODIN, ou ate apagar o abrindo.txt
local VERSAO = "02-01-a"
OdinVersao = VERSAO
OdinN = 59 -- sobe 1 a cada versao publicada: atualizar.lua compara por aqui
local MARCA = OdinPasta .. "/abrindo.txt"
local VISUAL = { ["odin/client"] = true, ["odin/cenas"] = true, ["odin/placar"] = true, ["odin/seta"] = true, ["odin/tabela"] = true, ["vBot/visual_alive"] = true }
local fase, vezes, pulos = "ok", 0, {}
pcall(function()
  if not g_resources.fileExists(MARCA) then return end
  local v, f, n, p = g_resources.readFileContents(MARCA):match("^(.-)|(.-)|(%d+)|(.-)|")
  if v ~= VERSAO then return end
  fase, vezes = f, tonumber(n)
  for x in p:gmatch("[^,]+") do pulos[x] = true end
end)
-- so conta como queda se o client foi aberto de novo; recarregar o bot ou trocar de char no mesmo client nao conta
local jogo = modules.game_bot
local mesmoClient = jogo.odinAbriu == true
jogo.odinAbriu = true
if mesmoClient then
  if vezes >= 3 then OdinSeguro = true end
elseif fase ~= "ok" then
  vezes = vezes + 1
  if VISUAL[fase] then pulos[fase] = true end
  if vezes >= 3 then OdinSeguro = true for x in pairs(VISUAL) do pulos[x] = true end end
else vezes = 0 end
if pulos["odin/client"] and pulos["odin/cenas"] then OdinSeguro = true end
local function marcar(f, n)
  local l = {}
  for x in pairs(pulos) do l[#l + 1] = x end
  pcall(function() g_resources.writeFileContents(MARCA, VERSAO .. "|" .. f .. "|" .. n .. "|" .. table.concat(l, ",") .. "|" .. os.date("%d/%m %H:%M:%S") .. "\n") end)
end
for _, file in ipairs(files) do
  marcar(file, vezes)
  -- um modulo com erro nao derruba os outros
  local ok, err = true, nil
  if not pulos[file] then ok, err = pcall(dofile, "/" .. file .. ".lua") end
  if not ok then warn("Modulo " .. file .. " nao carregou: " .. tostring(err)) end
end
marcar("rodando", vezes)
schedule(30000, function() marcar("ok", 0) end)
if OdinSeguro then schedule(3000, function() if Pala and Pala.aviso then Pala.aviso("MODO SEGURO: o client fechou sozinho antes, entao abri sem os efeitos visuais.", "perigo") end end) end

setDefaultTab("Main")

-- salva o arquivo deste char: a cada 10s e na hora em que ele sai ou morre
macro(10000, function() OdinSalvar() end)
macro(1000, semSomarTexto).palaTrava = true
local gb = modules.game_bot
gb.odinSalvar = OdinSalvar
if type(gb.save) == "function" and not gb.odinSave then
  local original = gb.save
  gb.odinSave = original
  gb.save = function()
    if gb.odinSalvar then pcall(gb.odinSalvar) end
    return original()
  end
end
