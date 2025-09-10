library ieee;
use ieee.std_logic_1164.all;

entity Button is
generic (
	debouncePeriod : integer := 2500000
);
port
(
    rst : in std_logic;
    clk : in std_logic;
    
    sw_in  : in std_logic;
	sw_out : out std_logic
);
end entity;

architecture rtl of Button is

	signal sync      : std_logic;
	signal sw_synced : std_logic;

	signal debounceCount      : integer;
	signal sw_debounced       : std_logic;
	signal sw_debounced_delay : std_logic;

begin
	 synchroniseSW:process(rst, clk)
    begin
        if rst = '1' then
            sync <= '0';
			sw_synced <= '0';
        elsif rising_edge(clk) then
            sync <= sw_in;
            sw_synced <= sync;
        end if;
    end process;
	 
	 debounceSW:process(rst, clk)
    begin
        if rst = '1' then
            debounceCount <= 0;
            sw_debounced <= '0';
        elsif rising_edge(clk) then
            if sw_synced = '1' then
                -- switch has been activated
                if debounceCount < debouncePeriod then
                    debounceCount <= debounceCount + 1;
                end if;
            else
                -- switch has been de-activated
                if debounceCount > 0 then
                    debounceCount <= debounceCount - 1;
                end if;
            end if;
            
            if debounceCount = debouncePeriod then
                sw_debounced <= '1';
            elsif debounceCount = 0 then
                sw_debounced <= '0';
            end if;
        end if;
    end process;
	 
	buttonEdge:process(rst, clk)
    begin
        if rst = '1' then
            sw_debounced_delay <= '0';
            sw_out <= '0';
        elsif rising_edge(clk) then
            sw_debounced_delay <= sw_debounced;
            if sw_debounced = '1' and sw_debounced_delay = '0' then
                sw_out <= '1';
            else
                sw_out <= '0';
            end if;
        end if;
    end process;
	 
end rtl;
