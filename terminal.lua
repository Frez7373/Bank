-- BANK PAYMENT TERMINAL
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
local MY_PORT = math.random(6001, 6900)

modem.open(MY_PORT)

math.randomseed(
    os.epoch("utc") % 2147483647
)

--------------------------------------------------
-- FILE
--------------------------------------------------

local TERMINAL_FILE =
    "terminal.dat"

--------------------------------------------------
-- HASH
--------------------------------------------------

local function hash(text)

    local result = 5381

    for i = 1, #text do

        result =
            (
                result * 33
                + string.byte(text, i)
            )
            % 2147483647
    end

    return tostring(result)
end

--------------------------------------------------
-- CARD
--------------------------------------------------

local function readCard()

    if not fs.exists("/disk/card.dat") then
        return nil
    end

    local file =
        fs.open(
            "/disk/card.dat",
            "r"
        )

    if not file then
        return nil
    end

    local text =
        file.readAll()

    file.close()

    if not text or text == "" then
        return nil
    end

    return textutils.unserialize(text)
end

local function cardInserted()

    return fs.exists("/disk/card.dat")
end

--------------------------------------------------
-- TERMINAL DATA
--------------------------------------------------

local function loadTerminal()

    if not fs.exists(
        TERMINAL_FILE
    ) then

        return nil
    end

    local file =
        fs.open(
            TERMINAL_FILE,
            "r"
        )

    if not file then
        return nil
    end

    local data =
        textutils.unserialize(
            file.readAll()
        )

    file.close()

    return data
end

local function saveTerminal(data)

    local file =
        fs.open(
            TERMINAL_FILE,
            "w"
        )

    file.write(
        textutils.serialize(data)
    )

    file.close()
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

        if not cardInserted()
            and data.action == "PAYMENT" then

            return nil,
                "CARD_REMOVED"
        end

        local event,
            side,
            channel,
            replyChannel,
            message =
            os.pullEvent(
                "modem_message"
            )

        if channel == MY_PORT then

            return message, nil
        end
    end
end

--------------------------------------------------
-- TEXT INPUT
-- Detects card removal while typing
--------------------------------------------------

local function inputField(
    text,
    password,
    checkCard
)

    write(text)

    local value = ""

    local timer =
        os.startTimer(0.5)

    while true do

        local event,
            p1,
            p2 =
            os.pullEvent()

        --------------------------------------------------
        -- CARD REMOVED
        --------------------------------------------------

        if event == "timer"
            and p1 == timer then

            if checkCard
                and not cardInserted() then

                return nil,
                    "CARD_REMOVED"
            end

            timer =
                os.startTimer(0.5)

        --------------------------------------------------
        -- CHARACTER
        --------------------------------------------------

        elseif event == "char" then

            value =
                value .. p1

            if password then
                write("*")
            else
                write(p1)
            end

        --------------------------------------------------
        -- PASTE
        --------------------------------------------------

        elseif event == "paste" then

            value =
                value .. p1

            if password then

                write(
                    string.rep(
                        "*",
                        #p1
                    )
                )

            else
                write(p1)
            end

        --------------------------------------------------
        -- KEY
        --------------------------------------------------

        elseif event == "key" then

            if p1 == keys.enter then

                print()

                return value, nil

            elseif p1 == keys.backspace then

                if #value > 0 then

                    value =
                        string.sub(
                            value,
                            1,
                            #value - 1
                        )

                    local x, y =
                        term.getCursorPos()

                    if x > 1 then

                        term.setCursorPos(
                            x - 1,
                            y
                        )

                        write(" ")

                        term.setCursorPos(
                            x - 1,
                            y
                        )
                    end
                end
            end
        end
    end
end

--------------------------------------------------
-- WAIT FOR CARD
--------------------------------------------------

local function waitForCard()

    while true do

        local card =
            readCard()

        if card then
            return card
        end

        term.clear()
        term.setCursorPos(1, 1)

        print("================================")
        print("         PAYMENT TERMINAL       ")
        print("================================")
        print()

        print(
            "STORE: "
            .. terminal.storeName
        )

        print()

        print("READY FOR PAYMENT")
        print()
        print("Please insert customer's")
        print("bank card.")

        sleep(0.5)
    end
end

--------------------------------------------------
-- TERMINAL REGISTRATION
--------------------------------------------------

local function registerTerminal()

    while true do

        term.clear()
        term.setCursorPos(1, 1)

        print("================================")
        print("        TERMINAL SETUP          ")
        print("================================")
        print()

        print("This terminal is not registered.")
        print()

        print("Enter the official")
        print("store name.")
        print()

        local storeName,
            errorCode =
            inputField(
                "Store name: ",
                false,
                false
            )

        if errorCode then

            print()
            print("Registration cancelled.")

            sleep(2)

        elseif not storeName
            or storeName == "" then

            print()
            print("Store name cannot be empty.")

            sleep(2)

        else

            print()
            print(
                "Registering terminal..."
            )

            local response =
                request({

                    action =
                        "REGISTER_MERCHANT",

                    storeName =
                        storeName
                })

            if response
                and response.success then

                terminal = {

                    terminalId =
                        response.terminalId,

                    storeName =
                        response.storeName,

                    status = "ACTIVE"
                }

                saveTerminal(
                    terminal
                )

                print()
                print("================================")
                print("       TERMINAL REGISTERED       ")
                print("================================")
                print()

                print(
                    "Store: "
                    .. terminal.storeName
                )

                print()

                print(
                    "Terminal ID:"
                )

                print(
                    terminal.terminalId
                )

                print()
                print("Terminal is ready.")

                sleep(4)

                return

            else

                print()
                print("REGISTRATION FAILED")

                if response then
                    print(
                        response.error
                    )
                end

                sleep(3)
            end
        end
    end
end

--------------------------------------------------
-- PAYMENT
--------------------------------------------------

local function makePayment(card)

    --------------------------------------------------
    -- CUSTOMER
    --------------------------------------------------

    term.clear()
    term.setCursorPos(1, 1)

    print("================================")
    print("            PAYMENT             ")
    print("================================")
    print()

    print(
        "Store: "
        .. terminal.storeName
    )

    print()

    print("Customer:")
    print(
        card.firstName
        .. " "
        .. card.lastName
    )

    print()

    --------------------------------------------------
    -- PRICE
    --------------------------------------------------

    local amount,
        errorCode =
        inputField(
            "Price: $",
            false,
            true
        )

    if errorCode ==
        "CARD_REMOVED" then

        return false
    end

    amount =
        tonumber(amount)

    if not amount
        or amount <= 0 then

        print()
        print("Invalid price.")
        print()
        print("Press ENTER...")

        local result =
            inputField(
                "",
                false,
                true
            )

        return result ~= nil
    end

    --------------------------------------------------
    -- CONFIRM PRICE
    --------------------------------------------------

    print()

    print(
        "Amount to pay: $"
        .. string.format(
            "%.2f",
            amount
        )
    )

    print()

    print(
        "Customer: "
        .. card.firstName
        .. " "
        .. card.lastName
    )

    print()

    print("Customer:")
    print("Enter your card password.")

    print()

    --------------------------------------------------
    -- PASSWORD
    --------------------------------------------------

    local password,
        errorCode2 =
        inputField(
            "Password: ",
            true,
            true
        )

    if errorCode2 ==
        "CARD_REMOVED" then

        return false
    end

    if not password then
        return false
    end

    --------------------------------------------------
    -- SEND PAYMENT
    --------------------------------------------------

    term.clear()
    term.setCursorPos(1, 1)

    print("================================")
    print("        PAYMENT PROCESSING      ")
    print("================================")
    print()

    print(
        "Store: "
        .. terminal.storeName
    )

    print()

    print(
        "Amount: $"
        .. string.format(
            "%.2f",
            amount
        )
    )

    print()
    print("Contacting bank...")

    local response,
        networkError =
        request({

            action = "PAYMENT",

            accountId =
                card.accountId,

            passwordHash =
                hash(password),

            amount =
                amount,

            terminalId =
                terminal.terminalId,

            device =
                terminal.terminalId,

            description =
                terminal.storeName
        })

    --------------------------------------------------
    -- CARD REMOVED
    --------------------------------------------------

    if networkError ==
        "CARD_REMOVED" then

        return false
    end

    --------------------------------------------------
    -- RESULT
    --------------------------------------------------

    term.clear()
    term.setCursorPos(1, 1)

    if response
        and response.success then

        print("================================")
        print("        PAYMENT SUCCESSFUL       ")
        print("================================")
        print()

        print(
            "Store: "
            .. terminal.storeName
        )

        print()

        print(
            "Amount: $"
            .. string.format(
                "%.2f",
                response.amount
            )
        )

        print()

        print("Payment approved.")

        print()

        print(
            "Transaction:"
        )

        print(
            response.transactionId
        )

        print()
        print("Money has been deducted")
        print("from the customer's account.")

    else

        print("================================")
        print("         PAYMENT ERROR           ")
        print("================================")
        print()

        if response then

            if response.error ==
                "INSUFFICIENT_FUNDS" then

                print(
                    "NOT ENOUGH MONEY"
                )

                print()

                print(
                    "The payment was declined."
                )

            elseif response.error ==
                "CARD_BLOCKED" then

                print(
                    "CARD IS BLOCKED"
                )

                print()

                print(
                    "The payment was declined."
                )

            elseif response.error ==
                "ACCESS_DENIED" then

                print(
                    "WRONG PASSWORD"
                )

                print()

                print(
                    "The payment was declined."
                )

            else

                print(
                    "PAYMENT FAILED"
                )

                print()

                print(
                    "Reason: "
                    .. response.error
                )
            end

        else

            print("BANK SERVER DID NOT RESPOND.")
        end
    end

    print()

    print(
        "Remove the card to continue."
    )

    --------------------------------------------------
    -- WAIT FOR REMOVAL
    --------------------------------------------------

    while cardInserted() do
        sleep(0.2)
    end

    return false
end

--------------------------------------------------
-- MAIN
--------------------------------------------------

terminal =
    loadTerminal()

if not terminal then

    registerTerminal()

else

    term.clear()
    term.setCursorPos(1, 1)

    print("================================")
    print("        PAYMENT TERMINAL        ")
    print("================================")
    print()

    print(
        "Store: "
        .. terminal.storeName
    )

    print(
        "Terminal: "
        .. terminal.terminalId
    )

    print()

    print("TERMINAL ONLINE")

    sleep(3)
end

--------------------------------------------------
-- PERMANENT LOOP
--------------------------------------------------

while true do

    local card =
        waitForCard()

    if card then

        local result =
            makePayment(card)

        if not result then

            term.clear()
            term.setCursorPos(1, 1)

            print("================================")
            print("        PAYMENT TERMINAL        ")
            print("================================")
            print()

            print(
                "Store: "
                .. terminal.storeName
            )

            print()

            if cardInserted() then

                print(
                    "Please remove the card."
                )

                while cardInserted() do
                    sleep(0.2)
                end
            end
        end
    end

    sleep(0.5)
end
