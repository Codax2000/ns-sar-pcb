DV regression
=============

Run on Wednesday, December 02, 2026, 12:53 AM Pacific.

Coverage across runs keeps the highest percent for each
coverpoint. A feature percent is the average of those.
Verilator reports a covergroup, not each coverpoint, so a
coverpoint uses its group's percent.
A run percent is the average of the groups in that log.

Test plan
---------

base_test
~~~~~~~~~

Runs: 1

* Start the 125 MHz clock and pulse reset.
* Leave the DAC idle, with no ENABLE write.

Features: none

reg_rw_test
~~~~~~~~~~~

Runs: 1

* Write ENABLE.dacp_enable to 1.
* Read AC_CONFIG back through the mirror.
* Check dacp_enable with UVM_CHECK.

Features: dac_reg_rw, dac_switchover, dac_power_down, dac_settings

dac_freq_change_test
~~~~~~~~~~~~~~~~~~~~

Runs: 1

* Write AC_CONFIG 0x00F8 and frequency 16384, then ENABLE.
* Wait until four compared frames have passed.
* Write AC_CONFIG 0x00E4 and frequency 4096, then ENABLE.
* Wait until four more compared frames have passed.

Features: dac_switchover, dac_data_values, dac_settings

dac_mode_switch_test
~~~~~~~~~~~~~~~~~~~~

Runs: 2

* Enable AC mode and let frames run.
* Write DC settings, then ENABLE.
* Check the next frame is the DC value.
* Enable AC mode again and let frames run.

Features: dac_switchover, dac_data_values, dac_settings

Features
--------

**dac_reg_rw**

SPI reads and writes update the DAC register mirror.

* none

**dac_switchover**

ENABLE switches AC and DC modes at phase zero.

* ``m_scoreboard.cov.cg.cp_mode``

**dac_power_down**

DAC5311 frames use power-down codes PD01 and PD10.

* ``m_dacp_cov.cg.cp_pd``
* ``m_dacn_cov.cg.cp_pd``

**dac_data_values**

Normal frames (PD 00) carry an 8-bit data field.

* ``m_dacp_cov.cg.cp_data``
* ``m_dacn_cov.cg.cp_data``

**dac_settings**

Settled frames are sampled with the mirrored frequency, clock divide, DC value, and mode.

* ``m_scoreboard.cov.cg.cp_freq``
* ``m_scoreboard.cov.cg.cp_div``
* ``m_scoreboard.cov.cg.cp_dc``
* ``m_scoreboard.cov.cg.cp_mode``

Latest regression
-----------------

.. csv-table:: Per-run results
   :file: dv_regression.csv
   :header-rows: 1

Feature summary
---------------

.. list-table::
   :header-rows: 1
   :widths: 18 42 15 15

   * - Feature
     - Description
     - Passed
     - Coverage %
   * - dac_reg_rw
     - SPI reads and writes update the DAC register mirror.
     - 1 / 1
     - n/a
   * - dac_switchover
     - ENABLE switches AC and DC modes at phase zero.
     - 4 / 4
     - 43.75
   * - dac_power_down
     - DAC5311 frames use power-down codes PD01 and PD10.
     - 1 / 1
     - 35.29
   * - dac_data_values
     - Normal frames (PD 00) carry an 8-bit data field.
     - 3 / 3
     - 35.29
   * - dac_settings
     - Settled frames are sampled with the mirrored frequency, clock divide, DC value, and mode.
     - 4 / 4
     - 43.75

Test summary
------------

.. list-table::
   :header-rows: 1
   :widths: 28 12 12 48

   * - Testcase
     - Runs
     - Passed
     - Features
   * - base_test
     - 1
     - 1
     - none
   * - reg_rw_test
     - 1
     - 1
     - dac_reg_rw, dac_switchover, dac_power_down, dac_settings
   * - dac_freq_change_test
     - 1
     - 1
     - dac_switchover, dac_data_values, dac_settings
   * - dac_mode_switch_test
     - 2
     - 2
     - dac_switchover, dac_data_values, dac_settings
