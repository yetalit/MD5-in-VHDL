library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity tb_md5 is
end entity;

architecture sim of tb_md5 is
    -------------------------------------------------------------------
    -- Constants
    -------------------------------------------------------------------
    constant CLK_PERIOD: time := 20 ns;  -- 50 MHz
    -------------------------------------------------------------------
    -- DUT Signals
    -------------------------------------------------------------------
    signal clk         : std_logic := '0';
    signal rst         : std_logic := '1';
    signal hash_sw     : std_logic := '1';
    signal read_start  : std_logic := '0';
    signal push_bit    : std_logic := '0';
    signal read_pin    : std_logic := '0';
    signal hash_output : std_logic_vector(127 downto 0);
    -------------------------------------------------------------------
    -- Test Input Data (128-bit message)
    -------------------------------------------------------------------
    constant test_data: std_logic_vector(127 downto 0) := x"0123456789ABCDEF0123456789ABCDEF";
begin
    -------------------------------------------------------------------
    -- Clock Generation
    -------------------------------------------------------------------
    clk_process: process
    begin
        while true loop
            clk <= '0';
            wait for CLK_PERIOD / 2;
            clk <= '1';
            wait for CLK_PERIOD / 2;
        end loop;
    end process;
	-------------------------------------------------------------------
    -- Data producer
    -------------------------------------------------------------------
    producer: process
    begin
		-- Send each bit of the 128-bit input
		for i in 127 downto 0 loop
			wait for 200000 ns;
			read_pin <= test_data(i); -- Send MSB first
			wait for 200000 ns;
			push_bit <= '1';
			if i = 127 then
				read_start <= '1';
			end if;
			wait for 200000 ns;
			push_bit <= '0';
			read_start <= '0';
		end loop;
		report "Producer cycle done";
    end process;
    -------------------------------------------------------------------
    -- Device Under Test (DUT)
    -------------------------------------------------------------------
    DUT: entity work.MD5
        port map (
            rst => rst,
            clk => clk,
            hash_sw => hash_sw,
            read_start => read_start,
            push_bit => push_bit,
            read_pin => read_pin,
            data_out_test => hash_output
        );
    -------------------------------------------------------------------
    -- Stimulus Process
    -------------------------------------------------------------------
    stim_proc: process
    begin
        -------------------------------------------------------------------
        -- RESET
        -------------------------------------------------------------------
		rst <= '1';
        wait for 100 ns;
        rst <= '0';
        wait for 100 ns;
        rst <= '1';
        wait for 200000 ns;
		-------------------------------------------------------------------
        -- Simulate hash button
        -------------------------------------------------------------------
        hash_sw <= '0';
		report "Button Down";
        wait for 50000000 ns;
        hash_sw <= '1';
		report "Button Up";
        -------------------------------------------------------------------
        -- Wait for MD5 FSM to complete
        -------------------------------------------------------------------
        wait for 150000000 ns;
        -------------------------------------------------------------------
        -- Print the resulting hash
        -------------------------------------------------------------------
        report "==== MD5 HASH RESULT ====";
        report "Input = " & to_hstring(test_data);
        report "Hash  = " & to_hstring(hash_output);
        report "==========================";

        assert false report "Simulation finished, stopping now." severity failure;
    end process;

end sim;
