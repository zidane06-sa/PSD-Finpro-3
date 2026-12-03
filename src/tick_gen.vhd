-- ============================================================================
-- tick_gen.vhd
-- Membagi clock 125 MHz menjadi pulsa "tick" periodik.
-- Semua timer (gerak lift, pintu, kedip LED) menghitung tick ini.
--
-- TICK_CYCLES = 12_500_000 -> 1 tick tiap 100 ms pada clock 125 MHz.
-- ============================================================================
library ieee;
use ieee.std_logic_1164.all;

entity tick_gen is
    generic (
        TICK_CYCLES : positive := 12_500_000
    );
    port (
        clk  : in  std_logic;
        rst  : in  std_logic;
        tick : out std_logic   -- pulsa 1 clock setiap TICK_CYCLES clock
    );
end entity tick_gen;

architecture rtl of tick_gen is
    signal count : natural range 0 to TICK_CYCLES - 1 := 0;
begin
    process (clk)
    begin
        if rising_edge(clk) then
            tick <= '0';
            if rst = '1' then
                count <= 0;
            elsif count = TICK_CYCLES - 1 then
                count <= 0;
                tick  <= '1';
            else
                count <= count + 1;
            end if;
        end if;
    end process;
end architecture rtl;
