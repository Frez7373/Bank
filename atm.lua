-- BANK ATM
-- CC:Tweaked

local modem = peripheral.find("modem")
local drive = peripheral.find("drive")

if not modem then
    error("Modem not found")
end

if not drive then
    error("Disk drive not found")
end

local BANK_PORT = 4200
local MY_PORT = math.random(7001, 7900)

modem.open(MY_PORT)

--------------------------------------------------
-- CARD
--------------------------------------------------

local function readCard()

    if not fs.exists("/disk/card.dat") then
        return nil
    end

    local file = fs.open("/disk/card.dat", "r")

    if not file then
        return nil
    end

    local data = file.readAll()
    file.close()

    if not data or data == "" then
        return nil
    end

    return textutils.unserialize(data)
end

local function cardInserted()
    return fs.exists("/disk/card.dat")
end

--------------------------------------------------
-- NETWORK
--------------------------------------------------

local function request(data)

    modem.transmit(
        BANK_PORT,
        MY_PORT,
        data
    )

    while true do

        if not cardInserted() then
            return nil, "CARD_REMOVED"
        end

        local event, side, channel,
            replyChannel, message =
            os.pullEvent("modem_message")

        if channel == MY_PORT then
            return message, nil
        end
    end
end

--------------------------------------------------
-- WAIT FOR CARD
--------------------------------------------------

local function waitForCard()

    while true do

        local card = readCard()

        if card then
            return card
        end

        term.clear()
        term.setCursorPos(1, 1)

        print("================================")
        print("             ATM                ")
        print("================================")
        print()
        print("        INSERT BANK CARD")
        print()
        print("       Waiting for card...")
        print()
        print("Insert your bank card")
        print("into the card reader.")

        sleep(0.5)
    end
end

--------------------------------------------------
-- CARD REMOVAL CHECK
--------------------------------------------------

local function waitForEnterOrRemoval()

    while true do

        if not cardInserted() then
            return false
        end

        local event, key =
            os.pullEvent("key")

        if key == keys.enter then
            return true
        end
    end
end

--------------------------------------------------
-- BALANCE
--------------------------------------------------

local function showBalance(card)

    term.clear()
    term.setCursorPos(1, 1)

    print("================================")
    print("         ACCOUNT BALANCE        ")
    print("================================")
    print()

    local response, errorCode =
        request({

            action = "BALANCE",

            accountId =
                card.accountId,

            passwordHash =
                card.passwordHash
        })

    if errorCode == "CARD_REMOVED" then
        return false
    end

    if response and response.success then

        print("Customer:")
        print(
            response.firstName
            .. " "
            .. response.lastName
        )

        print()
        print("Current balance:")
        print()
        print(
            "        $"
            .. tostring(
                response.balance
            )
        )

    else

        print("ERROR")
        print()

        if response then
            print(response.error)
        end
    end

    print()
    print("-------------------------------")
    print()
    print("Press ENTER to return.")

    return waitForEnterOrRemoval()
end

--------------------------------------------------
-- HISTORY
--------------------------------------------------

local function showHistory(card)

    term.clear()
    term.setCursorPos(1, 1)

    print("================================")
    print("       TRANSACTION HISTORY      ")
    print("================================")
    print()

    local response, errorCode =
        request({

            action = "HISTORY",

            accountId =
                card.accountId,

            passwordHash =
                card.passwordHash,

            limit = 10
        })

    if errorCode == "CARD_REMOVED" then
        return false
    end

    if not response or not response.success then

        print("ERROR")

        if response then
            print(response.error)
        end

    elseif #response.transactions == 0 then

        print("No transactions found.")

    else

        for _, tx in ipairs(
            response.transactions
        ) do

            if not cardInserted() then
                return false
            end

            local amount =
                string.format(
                    "%.2f",
                    tx.amount
                )

            local sign = ""

            if tx.amount > 0 then
                sign = "+"
            end

            print("-------------------------------")

            print(
                tx.type
                .. ": "
                .. sign
                .. amount
                .. "$"
            )

            if tx.description ~= "" then
                print(
                    tx.description
                )
            end

            print(tx.id)

            print(
                "Day "
                .. tostring(tx.day)
                .. " | "
                .. textutils.formatTime(
                    tx.time,
                    false
                )
            )
        end

        print("-------------------------------")
    end

    print()
    print("Press ENTER to return.")

    return waitForEnterOrRemoval()
end

--------------------------------------------------
-- CARD INFORMATION
--------------------------------------------------

local function showCardInfo(card)

    term.clear()
    term.setCursorPos(1, 1)

    print("================================")
    print("         CARD INFORMATION       ")
    print("================================")
    print()

    local response, errorCode =
        request({

            action = "CHECK_CARD",

            accountId =
                card.accountId
        })

    if errorCode == "CARD_REMOVED" then
        return false
    end

    if response and response.success then

        print(
            "Account number: "
            .. response.accountId
        )

        print()

        print(
            "Name: "
            .. response.firstName
            .. " "
            .. response.lastName
        )

        print()

        print(
            "Card status: "
            .. response.status
        )

        print()

        print("Card type: BANK CARD")

    else

        print("ERROR")

        if response then
            print(response.error)
        end
    end

    print()
    print("Press ENTER to return.")

    return waitForEnterOrRemoval()
end

--------------------------------------------------
-- MAIN MENU
--------------------------------------------------

local function mainMenu(card)

    while true do

        -- Check card before showing anything.
        if not cardInserted() then
            return
        end

        term.clear()
        term.setCursorPos(1, 1)

        print("================================")
        print("             ATM                ")
        print("================================")
        print()

        print(
            "Welcome, "
            .. card.firstName
            .. "!"
        )

        print()

        print("1. Check balance")
        print("2. Transaction history")
        print("3. Card information")
        print("4. Remove card")
        print()
        print("You can remove the card at any time.")
        print("The ATM will detect it automatically.")
        print()

        write("> ")

        -- Wait for either keyboard or card removal.
        while true do

            if not cardInserted() then
                return
            end

            local event, key =
                os.pullEvent("key")

            if key == keys.one then
                local result =
                    showBalance(card)

                if result == false then
                    return
                end

                break

            elseif key == keys.two then
                local result =
                    showHistory(card)

                if result == false then
                    return
                end

                break

            elseif key == keys.three then
                local result =
                    showCardInfo(card)

                if result == false then
                    return
                end

                break

            elseif key == keys.four then

                return
            end
        end
    end
end

--------------------------------------------------
-- PERMANENT ATM
--------------------------------------------------

while true do

    local card = waitForCard()

    if card then

        mainMenu(card)

    end

    -- Card was removed.
    term.clear()
    term.setCursorPos(1, 1)

    print("================================")
    print("             ATM                ")
    print("================================")
    print()
    print("CARD REMOVED")
    print()
    print("Please wait...")

    sleep(1)
end
