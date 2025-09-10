library ieee;
use ieee.std_logic_1164.all;

entity DataReceiver is
generic (
	BIT_WIDTH : integer
);
port (
	clk : in  std_logic;
	rst : in  std_logic;
	
	data_read  : in std_logic;
	read_start : in std_logic;
	push_bit   : in std_logic; 
	data_in    : in std_logic;
	data_ready : out std_logic;
	data_out   : out std_logic_vector(BIT_WIDTH-1 downto 0)
);
end DataReceiver;

architecture behavioral of DataReceiver is

	signal buff      : std_logic_vector(BIT_WIDTH-1 downto 0);
	signal bit_count : integer range 0 to BIT_WIDTH-1;

begin
	process(clk, rst)
	begin
	  if rst = '1' then
			data_ready <= '0';
			buff <= (others => '0');
			bit_count <= 0;
	  elsif rising_edge(clk) then
			if data_read = '1' and push_bit = '1' then
				data_ready <= '0';
				if bit_count > 0 or (bit_count = 0 and read_start = '1') then
					if bit_count = BIT_WIDTH-1 then
						data_out <= buff(BIT_WIDTH-2 downto 0) & data_in;
						data_ready <= '1';
						bit_count <= 0;
					else
						buff <= buff(BIT_WIDTH-2 downto 0) & data_in;
						bit_count <= bit_count + 1;
					end if;
				end if;
			end if;
	  end if;
	end process;

end behavioral;
