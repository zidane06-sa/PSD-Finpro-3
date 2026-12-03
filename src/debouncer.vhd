-- ============================================================================
-- debouncer.vhd
-- Menghilangkan bouncing push button dan menghasilkan pulsa 1 clock
-- tepat saat tombol ditekan (rising edge setelah sinyal stabil).
--
-- STABLE_CYCLES = 1_250_000 -> 10 ms pada clock 125 MHz.
-- ============================================================================
library ieee;
use ieee.std_logic_1164.all;

entity debouncer is
    generic (
        STABLE_CYCLES : positive := 1_250_000
    );
    port (
        clk       : in  std_logic;
        rst       : in  std_logic;
        btn_in    : in  std_logic;   -- sinyal mentah dari tombol
        btn_pulse : out std_logic    -- pulsa 1 clock saat tombol ditekan
    );
end entity debouncer;

architecture rtl of debouncer is
    signal sync0, sync1 : std_logic := '0';          -- sinkronisasi 2 flip-flop
    signal stable       : std_logic := '0';          -- nilai tombol yang sudah stabil
    signal count        : natural range 0 to STABLE_CYCLES - 1 := 0;
begin
    process (clk)
    begin
        if rising_edge(clk) then
            -- Sinkronisasi input asinkron ke domain clock
            sync0 <= btn_in;
            sync1 <= sync0;

            btn_pulse <= '0';

            if rst = '1' then
                stable <= '0';
                count  <= 0;
            elsif sync1 /= stable then
                -- Input berbeda dari nilai stabil: hitung berapa lama bertahan
                if count = STABLE_CYCLES - 1 then
                    stable <= sync1;
                    count  <= 0;
                    if sync1 = '1' then
                        btn_pulse <= '1';    -- tombol baru saja ditekan
                    end if;
                else
                    count <= count + 1;
                end if;
            else
                count <= 0;                  -- masih bouncing, ulang hitungan
            end if;
        end if;
    end process;
end architecture rtl;
