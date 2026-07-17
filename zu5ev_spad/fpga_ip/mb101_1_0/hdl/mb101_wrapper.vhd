library ieee;
use ieee.numeric_std.all;
use ieee.std_logic_1164.all;
library mb;
use mb.mb_vcomponents.all;

entity mb101_wrapper is
  port (
    -- Connection to the sensors.
    ma: out std_logic;
    mo: out std_logic;
    sl: in  std_logic;

    -- Start a new capture.
    getsens: in std_logic;

    -- AXI4-Lite.
    axi_aclk: in std_logic;
    axi_aresetn: in std_logic;
    axi_awvalid: in std_logic;
    axi_awready: out std_logic;
    -- The first 256 addresses go to the IP.  Address 256 is for the sensor
    -- position with the turn count added.
    axi_awaddr: in std_logic_vector(8 downto 0);
    axi_awprot: in std_logic_vector(2 downto 0);
    axi_wvalid: in std_logic;
    axi_wready: out std_logic;
    axi_wdata: in std_logic_vector(31 downto 0);
    axi_wstrb: in std_logic_vector(3 downto 0);
    axi_bvalid: out std_logic;
    axi_bready: in std_logic;
    axi_bresp: out std_logic_vector(1 downto 0);
    axi_arvalid: in std_logic;
    axi_arready: out std_logic;
    axi_araddr: in std_logic_vector(8 downto 0);
    axi_arprot: in std_logic_vector(2 downto 0);
    axi_rvalid: out std_logic;
    axi_rready: in std_logic;
    axi_rdata: out std_logic_vector(31 downto 0);
    axi_rresp: out std_logic_vector(1 downto 0);

    -- The encoder data from the first slave.  The 2 trailing bits NE and NW
    -- are dropped.  The configuration bit NOCRC in register 0xE7 has to be set
    -- when the data contains CRC for this output to work right.
    first_slave_position_tdata: out std_logic_vector(31 downto 0);
    first_slave_position_tvalid: out std_logic);
end entity mb101_wrapper;

library ieee;
use ieee.numeric_std.all;
use ieee.std_logic_1164.all;
entity sign_extend is
  port (
    long: out signed(31 downto 0);
    long_valid: out std_logic;
    short: in std_logic_vector(31 downto 0);
    short_valid: in std_logic;
    offset: in signed(31 downto 0);
    config_scdlen: in natural range 0 to 63;
    clock, resetn: in std_logic);
end entity sign_extend;

library ieee;
use ieee.numeric_std.all;
use ieee.std_logic_1164.all;
entity count_turns is
  port (
    long: out signed(31 downto 0);
    long_valid: out std_logic;
    short: in std_logic_vector(31 downto 0);
    short_valid: in std_logic;
    offset: in signed(31 downto 0);
    config_scdlen: in natural range 0 to 63;
    clock, resetn: in std_logic);
end entity count_turns;

architecture syn of mb101_wrapper is
  -- MB101 does not support reading and writing at the same time.  This signal
  -- marks which one is happening.
  type access_state_type is
    (idle, read_start, read_save_data, read_response, write_response);
  signal access_state: access_state_type;
  type all_registers_t is array(0 to 127) of std_logic_vector(31 downto 0);
  signal registers_written: all_registers_t;
  signal saved_addr: unsigned(6 downto 0);
  signal saved_read_data: std_logic_vector(31 downto 0);
  signal writen: std_logic;
  signal module_data: std_logic_vector(31 downto 0);
  signal module_ma, module_mo: std_logic_vector(1 to 1);
  -- Data directly from the sensor.  Some sensors such as the MHL200 do not
  -- output a turn count.  It is added by this module.
  signal short_data: std_logic_vector(31 downto 0);
  signal short_data_valid: std_logic;
  signal resetn_turn_counter: std_logic;
  -- Data extended to 32 bits with and without the turn count.
  signal with_turn_count, without_turn_count: signed(31 downto 0);
  signal with_turn_count_valid, without_turn_count_valid: std_logic;
  -- The selected 32-bit data depending on if the turn counter is enabled.
  signal selected_long_data: signed(31 downto 0);
  signal selected_long_data_valid: std_logic;
begin

  -- Turn AXI signals into the interface for MB101.

  convert_bus_ff: process (axi_aclk) is
  begin
    if rising_edge(axi_aclk) then
      if axi_aresetn = '0' then
        access_state <= idle;
        saved_addr <= (others => 'X');
        writen <= '1';
        axi_awready <= '0';
        axi_wready <= '0';
        axi_bresp <= "XX";
        axi_rdata <= (others => 'X');
        registers_written <= (others => (others => '0'));
      else
        saved_addr <= (others => 'X');
        writen <= '1';
        axi_awready <= '0';
        axi_wready <= '0';

        case access_state is
          when idle =>
            -- Here reads are given precedence.  The rationale is that then a
            -- read will not see the effects of a write that starts at the same
            -- time.
            if axi_arvalid then
              access_state <= read_start;
              saved_addr <= unsigned(axi_araddr(8 downto 2));
            elsif axi_awvalid and axi_wvalid then
              -- Only complete word writes are supported.
              if axi_wstrb = "1111" then
                if axi_awaddr(8) = '0' then
                  -- Only the lower 256 addresses go the MB101.
                  writen <= '0';
                end if;
                axi_bresp <= "00";
              else
                axi_bresp <= "10";
              end if;
              access_state <= write_response;
              saved_addr <= unsigned(axi_awaddr(8 downto 2));
              axi_awready <= '1';
              axi_wready <= '1';
            end if;

          when read_start =>
            access_state <= read_save_data;
            saved_read_data <= module_data;
            saved_addr <= saved_addr;
          when read_save_data =>
            -- It is possible to skip this step and make the read_start state go
            -- to the read_response state.  But it caused timing problems.
            access_state <= read_response;
            axi_rdata <=
              saved_read_data when saved_addr < 64 else
              std_logic_vector(selected_long_data) when saved_addr = 64 else
              registers_written(65) when saved_addr = 65 else
              (0 => registers_written(66)(0),
               others => '0') when saved_addr = 66 else
              (others => '0');
          when read_response =>
            if axi_rready then
              access_state <= idle;
            end if;

          when write_response =>
            if axi_bresp = "00" and axi_wready = '1' then
              registers_written(to_integer(saved_addr)) <= axi_wdata;
            end if;
            if axi_bready then
              access_state <= idle;
            end if;
        end case;
      end if;
    end if;
  end process convert_bus_ff;

  convert_bus_comb: process(all) is
  begin
    axi_bvalid <= '0';
    axi_arready <= '0';
    axi_rvalid <= '0';
    axi_rresp <= "00";
    case access_state is
      when write_response =>
        axi_bvalid <= '1';
      when read_start =>
        axi_arready <= '1';
      when read_response =>
        axi_rvalid <= '1';
      when others =>
        null;
    end case;
  end process convert_bus_comb;

  inst: mb0
    generic map (
      buswidth => 32,
      -- Configure the module not to latch the address.
      addressbus => 2,
      usesyncif => 1,
      usespi => 0,
      slaves => 8,
      channels => 1,
      numregs => 64,
      ramwidth => 32)
    port map (
      nres => axi_aresetn,
      clk => axi_aclk,
      te => '0',
      cfgadr => '0',
      cfgdb => '0', -- 32-bit
      cfgspi => '0',
      ncs => '0',
      adrin => std_logic_vector(saved_addr(5 downto 0)) & "00",
      ale => '1',
      int_nmot => '0',
      nwr_e => '1',
      nrd_rnw => writen,
      dbin => axi_wdata,
      dbout => module_data,
      dbdir => open,
      spi_ncs => '1',
      spi_clk => '0',
      spi_noe => open,
      spi_mosi => '0',
      spi_miso => open,
      ma => module_ma,
      mo => module_mo,
      sl => (1 => sl),
      getsens => getsens,
      eot => open,
      ner_i => '1',
      ner_o => open,
      q_cdm => open,
      q_cds => open,
      reserve => open,
      first_slave_data => short_data,
      first_slave_data_valid => short_data_valid);

  ma <= module_ma(1);
  mo <= module_mo(1);

  -- Find the 32-bit reading.

  find_reading_turn_counter_enabled: entity work.count_turns
    port map (
      long => with_turn_count,
      long_valid => with_turn_count_valid,
      short => short_data,
      short_valid => short_data_valid,
      offset => signed(registers_written(65)),
      config_scdlen => to_integer(unsigned(registers_written(48)(5 downto 0))),
      clock => axi_aclk,
      resetn => resetn_turn_counter);

  find_reading_turn_counter_disabled: entity work.sign_extend
    port map (
      long => without_turn_count,
      long_valid => without_turn_count_valid,
      short => short_data,
      short_valid => short_data_valid,
      offset => signed(registers_written(65)),
      config_scdlen => to_integer(unsigned(registers_written(48)(5 downto 0))),
      clock => axi_aclk,
      resetn => resetn_turn_counter);

  find_full_reading: process(axi_aclk) is
  begin
    if rising_edge(axi_aclk) then
      if axi_aresetn = '0' then
        resetn_turn_counter <= '0';
        selected_long_data <= (others => '0');
        selected_long_data_valid <= '0';
        first_slave_position_tdata <= (others => '0');
        first_slave_position_tvalid <= '0';
      else
        resetn_turn_counter <=
          '0' when writen = '0' and (saved_addr = 48 or saved_addr = 66) else
          '1';
        -- This bit controls whether the turn counter is enabled.
        if registers_written(66)(0) then
          selected_long_data <= with_turn_count;
          selected_long_data_valid <= with_turn_count_valid;
        else
          selected_long_data <= without_turn_count;
          selected_long_data_valid <= without_turn_count_valid;
        end if;
        first_slave_position_tdata <= std_logic_vector(selected_long_data);
        first_slave_position_tvalid <= selected_long_data_valid;
      end if;
    end if;
  end process find_full_reading;
end architecture syn;

architecture syn of count_turns is
  -- The 2 most significant bits of the data.
  signal old_data_high: std_logic_vector(1 downto 0);
  -- The single turn data.
  signal short_saved: std_logic_vector(31 downto 0);
  -- The turn count.
  signal turn_count: signed(29 downto 0);
  signal turn_count_valid: std_logic;
  -- The turn count along the single turn data but without the offset applied.
  signal without_offset: signed(31 downto 0);
  signal without_offset_valid: std_logic;
begin
  count_turns: process (clock) is
    variable new_data_high: std_logic_vector(1 downto 0);
  begin
    if rising_edge(clock) then
      if resetn = '0' then
        turn_count <= (others => '0');
        old_data_high <= (others => '0');
        turn_count_valid <= '0';
        without_offset <= (others => '0');
        without_offset_valid <= '0';
      else
        -- Count the turns by looking at the top 2 bits.
        new_data_high(0) := short(config_scdlen - 3);
        new_data_high(1) := short(config_scdlen - 2);
        if short_valid then
          if old_data_high = "00" and new_data_high = "11" then
            turn_count <= turn_count - 1;
          elsif old_data_high = "11" and new_data_high = "00" then
            turn_count <= turn_count + 1;
          end if;
          old_data_high <= new_data_high;
          short_saved <= short;
        end if;
        turn_count_valid <= short_valid;

        -- Combine the turn count and the single turn data.
        for i in without_offset'range loop
          -- The configured number is the number of bits excluding the CRC but
          -- including the error and warning bits.  Those 2 bits are dropped.
          -- When the register contains 3, there are 4 bits including the error
          -- and warning bits, or 2 bits not including the error and warning
          -- bits.
          without_offset(i) <= 'X' when config_scdlen < 3 else
                               short_saved(i) when i < config_scdlen - 1 else
                               turn_count(i - (config_scdlen - 1));
        end loop;
        without_offset_valid <= turn_count_valid;

        -- Add the offset.  It happens after the turns are counted so that
        -- changing the offset does not affect the turn count.
        long <= without_offset + offset;
        long_valid <= without_offset_valid;
      end if;
    end if;
  end process count_turns;
end architecture syn;

architecture syn of sign_extend is
  signal with_offset: signed(31 downto 0);
  signal with_offset_valid: std_logic;
begin
  sign_extend: process(clock) is
  begin
    if rising_edge(clock) then
      if resetn = '0' then
        with_offset <= (others => '0');
        with_offset_valid <= '0';
        long <= (others => '0');
        long_valid <= '0';
      else
        with_offset <= signed(short) + offset;
        with_offset_valid <= short_valid;
        for i in long'range loop
          long(i) <= 'X' when config_scdlen < 2 else
                     with_offset(i) when i < config_scdlen - 1 else
                     with_offset(config_scdlen - 2);
        end loop;
        long_valid <= with_offset_valid;
      end if;
    end if;
  end process sign_extend;
end architecture syn;
