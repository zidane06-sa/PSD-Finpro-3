-- ============================================================================
-- lift_pkg.vhd
-- Konstanta, tipe data, dan fungsi bantu yang dipakai bersama semua modul.
-- ============================================================================
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

package lift_pkg is
    -- Jumlah lantai gedung (lantai 1..4 disimpan sebagai indeks 0..3)
    constant NUM_FLOORS : positive := 4;

    -- Posisi lantai: 2 bit cukup untuk 4 lantai
    subtype floor_t is unsigned(1 downto 0);

    -- State FSM utama lift
    type lift_state_t is (
        S_IDLE,        -- diam, pintu tertutup, menunggu / memutuskan arah
        S_MOVE_UP,     -- bergerak naik satu lantai
        S_MOVE_DOWN,   -- bergerak turun satu lantai
        S_DOOR_OPEN,   -- pintu terbuka
        S_DOOR_CLOSE   -- pintu sedang menutup (bisa dibuka lagi)
    );

    -- Mengubah nomor lantai jadi one-hot, contoh: 2 -> "0100"
    function onehot(f : floor_t) return std_logic_vector;
end package lift_pkg;

package body lift_pkg is
    function onehot(f : floor_t) return std_logic_vector is
        variable r : std_logic_vector(NUM_FLOORS-1 downto 0) := (others => '0');
    begin
        r(to_integer(f)) := '1';
        return r;
    end function;
end package body lift_pkg;
