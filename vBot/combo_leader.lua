setDefaultTab("PVP")
addLabel("Combo Leader", "")
UI.Separator()

function comboLeader(parent)
    local leaderTarget = nil

    -- Detecta quando o líder atira em algo
    onMissle(function(missle)
        if not storage.comboLeaderName or storage.comboLeaderName == "" then
            return
        end

        local src = missle:getSource()
        if src.z ~= posz() then
            return
        end

        local from = g_map.getTile(src)
        local to = g_map.getTile(missle:getDestination())
        if not from or not to then
            return
        end

        local fromCreatures = from:getCreatures()
        local toCreatures = to:getCreatures()
        if #fromCreatures ~= 1 or #toCreatures ~= 1 then
            return
        end

        local shooter = fromCreatures[1]
        local target = toCreatures[1]

        -- Se o líder atirou, salva o alvo e ataca imediatamente
        if shooter:getName():lower() == storage.comboLeaderName:lower() then
            -- Só troca se for um alvo diferente
            if not leaderTarget or leaderTarget:getId() ~= target:getId() then
                leaderTarget = target
                g_game.attack(leaderTarget)
            end
        end
    end)

    -- Detecta quando o líder usa spell de ataque
    onTalk(function(name, level, mode, text, channelId, pos)
        if not storage.comboLeaderName or storage.comboLeaderName == "" then
            return
        end

        -- Se o líder falou uma spell de ataque
        if name:lower() == storage.comboLeaderName:lower() and isAttSpell(text) then
            -- Procura o alvo mais próximo do líder
            local leader = getCreatureByName(storage.comboLeaderName)
            if leader then
                local creatures = getSpectators()
                local closestTarget = nil
                local minDistance = 999

                for _, creature in pairs(creatures) do
                    if creature:isMonster() then
                        local leaderPos = leader:getPosition()
                        local creaturePos = creature:getPosition()
                        local distance = math.max(math.abs(leaderPos.x - creaturePos.x),
                            math.abs(leaderPos.y - creaturePos.y))

                        if distance < minDistance and distance <= 8 then
                            minDistance = distance
                            closestTarget = creature
                        end
                    end
                end

                if closestTarget then
                    -- Só troca se for um alvo diferente
                    if not leaderTarget or leaderTarget:getId() ~= closestTarget:getId() then
                        leaderTarget = closestTarget
                        g_game.attack(leaderTarget)
                    end
                end
            end
        end
    end)

    -- Macro para manter o alvo
    macro(5, "Leader Target", nil, function()
        if not storage.comboLeaderName or storage.comboLeaderName == "" then
            return
        end

        -- Apenas limpa alvo morto
        if leaderTarget and leaderTarget:getHealthPercent() <= 0 then
            leaderTarget = nil
        end
    end, parent)

    -- Input para colocar o nome do líder
    UI.Separator()
    UI.Label("Lider do Combo:")
    addTextEdit("comboLeaderName", storage.comboLeaderName or "", function(widget, text)
        storage.comboLeaderName = text
        leaderTarget = nil
    end, parent)
    UI.Separator()
end
comboLeader(batTab)
