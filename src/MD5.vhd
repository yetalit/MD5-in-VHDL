library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity MD5 is
generic (
	BIT_WIDTH: integer := 128
);
port
(
	rst : in std_logic;
	clk : in std_logic;
	
	hash_sw: in std_logic;
	
	read_start : in std_logic;
	push_bit   : in std_logic;
	read_pin   : in std_logic;
	-- For testing purposes
	data_out_test: out std_logic_vector(127 downto 0)
);
end entity;

architecture rtl of MD5 is
	
	constant ZERO_PADDING: std_logic_vector(446 downto 0) := (others => '0');
	
	function last_64(val : integer) return std_logic_vector is
		variable tmp : std_logic_vector(63 downto 0);
		variable v : unsigned(63 downto 0) := to_unsigned(val, 64);
	begin
		for i in 0 to 7 loop
			tmp(i*8 + 7 downto i*8) := std_logic_vector(v((7 - i)*8 + 7 downto (7 - i)*8));
		end loop;
		return tmp;
	end function;
	
	function reverse_byte(val : unsigned(31 downto 0)) return unsigned is
	variable result : unsigned(31 downto 0);
	begin
		for i in 0 to 3 loop
			result(i*8 + 7 downto i*8) := val((3 - i)*8 + 7 downto (3 - i)*8);
		end loop;
	return result;
	end function;
	
	function fromIndex(
		i : integer;
		m : integer;
		a : integer
	) return integer is
	begin
		return 511-((m*i+a) mod 16)*32;
	end function;
	
	-- Define array type for 64 words of 32-bit constants
    type word32_array is array (0 to 63) of unsigned(31 downto 0);

    -- Define array type for 64 integer rotation amounts
    type int_array is array (0 to 63) of integer;

    -- MD5 Constants K (from RFC 1321), in hex
    constant K: word32_array := (
        x"d76aa478", x"e8c7b756", x"242070db", x"c1bdceee",
        x"f57c0faf", x"4787c62a", x"a8304613", x"fd469501",
        x"698098d8", x"8b44f7af", x"ffff5bb1", x"895cd7be",
        x"6b901122", x"fd987193", x"a679438e", x"49b40821",
        x"f61e2562", x"c040b340", x"265e5a51", x"e9b6c7aa",
        x"d62f105d", x"02441453", x"d8a1e681", x"e7d3fbc8",
        x"21e1cde6", x"c33707d6", x"f4d50d87", x"455a14ed",
        x"a9e3e905", x"fcefa3f8", x"676f02d9", x"8d2a4c8a",
        x"fffa3942", x"8771f681", x"6d9d6122", x"fde5380c",
        x"a4beea44", x"4bdecfa9", x"f6bb4b60", x"bebfbc70",
        x"289b7ec6", x"eaa127fa", x"d4ef3085", x"04881d05",
        x"d9d4d039", x"e6db99e5", x"1fa27cf8", x"c4ac5665",
        x"f4292244", x"432aff97", x"ab9423a7", x"fc93a039",
        x"655b59c3", x"8f0ccc92", x"ffeff47d", x"85845dd1",
        x"6fa87e4f", x"fe2ce6e0", x"a3014314", x"4e0811a1",
        x"f7537e82", x"bd3af235", x"2ad7d2bb", x"eb86d391"
    );
    -- MD5 Rotation amounts R
    constant R: int_array := (
        7, 12, 17, 22,  7, 12, 17, 22,
        7, 12, 17, 22,  7, 12, 17, 22,
        5,  9, 14, 20,  5,  9, 14, 20,
        5,  9, 14, 20,  5,  9, 14, 20,
        4, 11, 16, 23,  4, 11, 16, 23,
        4, 11, 16, 23,  4, 11, 16, 23,
        6, 10, 15, 21,  6, 10, 15, 21,
        6, 10, 15, 21,  6, 10, 15, 21
    );

	type States is (IDLE, READING, PADDING, INIT, STEP1, STEP2, STEP3, STEP4, DONE);
	signal state : States;

	signal do_hash: std_logic;
	
	signal auto_start  : std_logic;
	signal auto_push   : std_logic;
	signal data_read   : std_logic;
	signal data_ready  : std_logic;
	signal data        : std_logic_vector(BIT_WIDTH-1 downto 0);
	signal data_padded : unsigned(511 downto 0);
	signal data_out    : unsigned(127 downto 0);
	
	signal A : unsigned(31 downto 0);
	signal B : unsigned(31 downto 0);
	signal C : unsigned(31 downto 0);
	signal D : unsigned(31 downto 0);
	
	signal word_index: integer;
	
begin

	sw1: entity work.Button
	generic map (
		debouncePeriod => 500000
    )
	port map (
		rst => not(rst),
		clk => clk,
		sw_in => not(hash_sw),
		sw_out => do_hash
	);
	
	r_start1: entity work.Button
	generic map (
		debouncePeriod => 5000
    )
	port map (
		rst => not(rst),
		clk => clk,
		sw_in => read_start,
		sw_out => auto_start
	);
	
	push1: entity work.Button
	generic map (
		debouncePeriod => 5000
	)
	port map (
		rst => not(rst),
		clk => clk,
		sw_in => push_bit,
		sw_out => auto_push
	);
	
	receiver1: entity work.DataReceiver
	generic map (
		BIT_WIDTH => BIT_WIDTH
    )
	port map (
		clk => clk,
		rst => not(rst),
		data_read => data_read,
		read_start => auto_start,
		push_bit => auto_push,
		data_in => read_pin,
		data_out => data,
		data_ready => data_ready
   );
	
	process(clk, rst)
	begin
		if rst = '0' then
			state <= IDLE;
			data_read <= '0';
			data_out <= (others => '0');
		elsif rising_edge(clk) then
			case state is
				when IDLE =>
					data_read <= '0';
					if do_hash = '1' then
						data_read <= '1';
						state <= READING;
					end if;
				when READING =>
					if data_ready = '1' then
						data_read <= '0';
						state <= PADDING;
					end if;
				when PADDING =>
					data_padded <= unsigned(
						data & -- Original data
						'1' & -- Append a single '1' bit
						ZERO_PADDING((446 - BIT_WIDTH) downto 0) & -- Pad with 0s to reach 448 bits
						last_64(BIT_WIDTH));
					state <= INIT;
				when INIT =>
					A <= x"67452301";
					B <= x"efcdab89";
					C <= x"98badcfe";
					D <= x"10325476";
					word_index <= 0;
					state <= STEP1;
				when STEP1 =>
					A <= D;
					C <= B;
					D <= C;
					B <= rotate_left(
					((B and C) or ((not B) and D)) + A +
					reverse_byte(data_padded(fromIndex(word_index, 1, 0) downto fromIndex(word_index, 1, 0)-31)) + K(word_index), R(word_index)) + B;
					data_padded(fromIndex(word_index, 1, 0) downto fromIndex(word_index, 1, 0)-31) <= reverse_byte(data_padded(fromIndex(word_index, 1, 0) downto fromIndex(word_index, 1, 0)-31));
					word_index <= word_index + 1;
					if word_index = 15 then
						state <= STEP2;
					end if;
				when STEP2 =>
					A <= D;
					C <= B;
					D <= C;
					B <= rotate_left(
					((D and B) or ((not D) and C)) + A +
					(data_padded(fromIndex(word_index, 5, 1) downto fromIndex(word_index, 5, 1)-31)) + K(word_index), R(word_index)) + B;
					word_index <= word_index + 1;
					if word_index = 31 then
						state <= STEP3;
					end if;
				when STEP3 =>
					A <= D;
					C <= B;
					D <= C;
					B <= rotate_left(
					(B xor C xor D) + A +
					(data_padded(fromIndex(word_index, 3, 5) downto fromIndex(word_index, 3, 5)-31)) + K(word_index), R(word_index)) + B;
					word_index <= word_index + 1;
					if word_index = 47 then
						state <= STEP4;
					end if;
				when STEP4 =>
					A <= D;
					C <= B;
					D <= C;
					B <= rotate_left(
					(C xor (B or not D)) + A +
					(data_padded(fromIndex(word_index, 7, 0) downto fromIndex(word_index, 7, 0)-31)) + K(word_index), R(word_index)) + B;
					word_index <= word_index + 1;
					if word_index = 63 then
						state <= DONE;
					end if;
				when DONE =>
					data_out <= reverse_byte(A + x"67452301") & reverse_byte(B + x"efcdab89") & reverse_byte(C + x"98badcfe") & reverse_byte(D + x"10325476");
					state <= IDLE;
				when others =>
					state <= IDLE;
			end case;
		end if;
	end process;
	
	-- For testing purposes
	data_out_test <= std_logic_vector(data_out);
end rtl;
