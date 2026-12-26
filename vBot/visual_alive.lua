setDefaultTab("Tools")
UI.Label("Visual Alive")
UI.Separator()
--[[Esconder Magias Laranjas da tela]]--
TH = macro(100, "Esconde Mensagens Laranjas", function() end)
onStaticText(function(thing, text)
    if TH.isOff() then return end
    -- Permite mensagens de "says:" e informações de look
    if not text:find('says:') and not text:find('You see') then
        g_map.cleanTexts()
    end
end)

--[[Esconder MAGIAS(SPRITES)]]--
sprh = macro(100, "Esconde Sprite Magias", function() end)
onAddThing(function(tile, thing)
    if sprh.isOff() then return end
    if thing:isEffect() then
        thing:hide()
    end
end)