-- BANK CARD MANAGER

local modem = peripheral.find("modem")
local drive = peripheral.find("drive")

if not modem then
    error("Modem not found")
end

if not drive then
    error("Disk drive not found")
end

local BANK_PORT = 4200
local MY_PORT = math.random(5001, 5900)

modem.open(MY_PORT)

math.randomseed(os.epoch("utc") % 2147483647)

--------------------------------------------------
-- HASH
--------------------------------------------------

local function hash(text)
    local result = 5381

    for i = 1, #text do
        result =
            (result * 33 + string.byte(text, i))
            % 2147483647
    end

    return tostring(result)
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

        local _, side, channel,
            replyChannel, message =
            os.pullEvent("modem_message")

        if channel == MY_PORT then
            return message
        end
    end
end

--------------------------------------------------
-- DISK
--------------------------------------------------

local function waitForDisk()

    while true do

        if fs.exists("/disk") then
            return true
        end

        term.clear()
        term.setCursorPos(1, 1)

        print("================================")
        print("        BANK CARD MANAGER       ")
        print("================================")
        print()
        print("Insert a blank floppy disk.")
        print()
        print("Waiting for disk...")

        sleep(1)
    end
end

--------------------------------------------------
-- MAIN
--------------------------------------------------

while true do

    term.clear()
    term.setCursorPos(1, 1)

    print("================================")
    print("        BANK CARD MANAGER       ")
    print("================================")
    print()
    print("1. Create new card")
    print("2. Read inserted card")
    print("0. Exit")
    print()

    write("> ")
    local choice = read()

    if choice == "1" then

        waitForDisk()

        term.clear()
        term.setCursorPos(1, 1)

        print("CREATE BANK ACCOUNT")
        print()

        write("Login: ")
        local username = read()

        write("Password: ")
        local password = read("*")

        print()

        write("First name: ")
        local firstName = read()

        write("Last name: ")
        local lastName = read()

        if username == "" or password == "" then

            print()
            print("Login and password are required.")
            sleep(2)

        else

            local passwordHash =
                hash(password)

            print()
            print("Creating account...")

            local response =
                request({
                    action = "REGISTER",

                    username = username,

                    passwordHash =
                        passwordHash,

                    firstName = firstName,

                    lastName = lastName
                })

            if response.success then

                local card = {

                    version = 2,

                    cardType =
                        "BANK_CARD",

                    accountId =
                        response.accountId,

                    username =
                        response.username,

                    passwordHash =
                        response.passwordHash,

                    firstName =
                        response.firstName,

                    lastName =
                        response.lastName
                }

                local file =
                    fs.open(
                        "/disk/card.dat",
                        "w"
                    )

                file.write(
                    textutils.serialize(card)
                )

                file.close()

                print()
                print("================================")
                print("          CARD CREATED           ")
                print("================================")
                print()
                print("Account: "
                    .. response.accountId)

                print()
                print("Card has been written to floppy.")
                print()
                print("Balance: $0")
                print()
                print("Do NOT remove the disk until finished.")
                print()

                sleep(4)

            else

                print()
                print("ERROR:")
                print(response.error)

                sleep(3)
            end
        end

    elseif choice == "2" then

        if not fs.exists("/disk/card.dat") then

            term.clear()
            term.setCursorPos(1, 1)

            print("Insert a bank card.")

            sleep(2)

        else

            local file =
                fs.open(
                    "/disk/card.dat",
                    "r"
                )

            local card =
                textutils.unserialize(
                    file.readAll()
                )

            file.close()

            term.clear()
            term.setCursorPos(1, 1)

            if card then

                print("BANK CARD")
                print("----------------")
                print("Account: "
                    .. card.accountId)

                print("Name: "
                    .. card.firstName
                    .. " "
                    .. card.lastName)

                print("Login: "
                    .. card.username)

                print()
                print("Balance is NOT stored")
                print("on this disk.")
            else
                print("Invalid bank card.")
            end

            print()
            print("Press ENTER...")
            read()
        end

    elseif choice == "0" then

        break
    end
end
