#! perl

use warnings;
use strict;
use utf8;

use HA::MQTT::Device;
use Text::Template::Tiny;

# Generate HA YAML for Growatt7k.

my $d = HA::MQTT::Device->new
  ( name              => "Bresser51",
    prefix            => "Bresser51",
    root              => "rtl_433/bresser51",
    topic_root        => "bresser51",
    model             => "Bresser 5 in 1",
    manufacturer      => "Bresser",
    identifiers       => [ "bresser51" ],
    sw_version        => "1.0",
  );

my @sensors =
  (
   { name => "Serial number",
     topic => "id" },
   { name => "Temperature (°C)",
     topic => "temperature_C",
     state_class => "measurement",
     value => "float" },
   { name => "Humidity (%)",
     device_class => "humidity",
     state_class => "measurement",
     value => "int" },
   { name => "Wind Gust (m/s)",
     topic => "wind_max_m_s",
     value => "float" },
   { name => "Wind Speed (m/s)",
     topic => "wind_avg_m_s",
     value => "float" },
   { name => "Wind Direction Unadjusted(°)",
     icon => "mdi:compass-rose",
     topic => "wind_dir_deg",
     value => "int" },
   { name => "Rain Unadjusted (mm)",
     icon => "mdi:weather-rainy",
     topic => "rain_mm",
     state_class => "total_increasing",
     value => "float1" },
   { name => "Time",
     device_class => "timestamp",
     icon => "mdi:clock-outline" },
   { name => "Battery",
     type => "binary",
     device_class => "battery",
     topic => "battery_ok",
     payload_on => 0,
     payload_off => 1 },
  );

$d->add_sensor($_) for @sensors;

binmode STDOUT => ':utf8';

my $res = $d->generate;

my $xp = Text::Template::Tiny->new( %$res );

print $d->detab( $xp->expand($_) ) while <DATA>;

__DATA__
# Bresser 5-in-1 / Bresser 6-in-1 / Bresser 7-in-1      -*-hass-*-
#
# WARNING: THIS IS A GENERATED FILE. CHANGES WILL BE LOST!

script:

[% script %]

homeassistant:
  customize:
[% customize %]

# Helpers.

input_number:

  # Just in case the weather station is not precisely aimed at the
  # north, enter the difference here. So if the station is e.g. aimed
  # east you would put 90 here.

  bresser51_dir_corr:
    name: Direction Correction
    min: -359
    max: 359
    step: 1
    mode: slider
    unit_of_measurement: "°"
    icon: mdi:axis-z-rotate-clockwise

  # The weather station resets its values when the batteries are
  # changed. To cope with that, we maintain a helper with an
  # offset value.
  # Sensor bresser51_rain_offset gives the value of the
  # corresponding input_number sensor.

  bresser51_rain_offset:
    name: Rain Correction
    initial: 3668
    min: 0.0
    max: 9999999.9
    step: 0.1
    mode: box
    unit_of_measurement: "mm"

  # This is to remember the earliest value (max 168h).
  bresser51_rain_earliest:
    name: Earliest Rain Value
    min: 0.0
    max: 9999999.9
    step: 0.1
    mode: box
    unit_of_measurement: "mm"

# Fetching history data from PostgreSQL recorder db.
# Must now be done via UI. Such a shame!
# Hey, it's back! And the default is now to use the recorder db.

sql:

  - name: Bresser51 DB Rain 1H
    query: >-
      SELECT state FROM states
      WHERE metadata_id IN ( SELECT metadata_id
                             FROM states_meta
                             WHERE entity_id = 'sensor.bresser51_rain' )
            AND last_updated_ts < extract(epoch from CURRENT_TIMESTAMP) - 3600
      ORDER BY last_updated_ts DESC
      LIMIT 1;
    column: state
    unit_of_measurement: mm
    device_class: precipitation
    state_class: measurement

  - name: Bresser51 DB Rain 24H
    query: >-
      SELECT state FROM states
      WHERE metadata_id IN ( SELECT metadata_id
                             FROM states_meta
                             WHERE entity_id = 'sensor.bresser51_rain' )
            AND last_updated_ts < extract(epoch from CURRENT_TIMESTAMP) - 86400
      ORDER BY last_updated_ts DESC
      LIMIT 1;
    column: state
    unit_of_measurement: mm
    device_class: precipitation
    state_class: measurement

  - name: Bresser51 DB Rain 168H
    query: >-
      SELECT state FROM states
      WHERE metadata_id IN ( SELECT metadata_id
                             FROM states_meta
                             WHERE entity_id = 'sensor.bresser51_rain' )
            AND last_updated_ts < extract(epoch from CURRENT_TIMESTAMP) - 604800
      ORDER BY last_updated_ts DESC
      LIMIT 1;
    column: state
    unit_of_measurement: mm
    device_class: precipitation
    state_class: measurement

template:

  - sensor:

      # Adjust for not being north-oriented.
      - name: Bresser51 Wind Direction
        unique_id: bresser51_wind_direction
        state: >-
          {{ (
               (states('sensor.bresser51_wind_direction_unadjusted')|int)
             - (states('sensor.bresser51_dir_corr')|int)
             ) % 360 }}
        unit_of_measurement: "°"
        availability: "{{ states('sensor.bresser51_wind_direction_unadjusted') != 'unknown' }}"
        icon: mdi:compass-rose

      - name: Bresser51 Dir Corr
        unique_id: bresser51_dir_corr
        state: "{{ states('input_number.bresser51_dir_corr') }}"
        unit_of_measurement: "°"
        icon: mdi:axis-z-rotate-clockwise

      # Map heading in degrees to discrete values 0..16
      # Note that the bresser sensor returns values:
      #  0 22 45 68 90 112 135 158 180 202 225 248 270 292 315 338 360?
      - name: Bresser51 Wind Direction Sector
        unique_id: bresser51_wind_direction_sector
        icon: mdi:compass-rose
        state: >-
          {{ (
          (states('sensor.bresser51_wind_direction')|int) /
          22 ) | int % 16 }}

      # The adjusted direction, in degrees. 0 22.5 45 67.5 ...
      - name: Bresser51 Wind Direction Sector Adjusted
        unique_id: bresser51_wind_direction_sector_adjusted
        unit_of_measurement: "°"
        icon: mdi:compass-rose
        state: >-
          {{ (states('sensor.bresser51_wind_direction_sector')|int) * 22.5 }}

      # Map sector to symbolic naam.
      - name: Bresser51 Wind Direction Naam
        unique_id: bresser51_wind_direction_naam
        icon: mdi:compass-rose
        state: |
          {% set names = "N NNO NO ONO O OZO ZO ZZO Z ZZW ZW WZW W WNW NW NNW N".split() %}
          {{ names[states('sensor.bresser51_wind_direction_sector')|int] }}

      # Map sector to symbolic name.
      - name: Bresser51 Wind Direction Name
        unique_id: bresser51_wind_direction_name
        icon: mdi:compass-rose
        state: |
          {% set names = "N NNE NE ENE E ESE SE SSE S SSW SW WSW W WNW NW NNW N".split() %}
          {{ names[states('sensor.bresser51_wind_direction_sector')|int] }}


      # Wind force.
      - name: Bresser51 Wind Beaufort
        unique_id: bresser51_wind_beaufort
        unit_of_measurement: "Bft"
        icon: mdi:windsock
        state: |
          {{(((states('sensor.bresser51_wind_speed') | float) / 0.836) ** (2/3)) | round(0, 'ceil')}}
        availability: "{{ states('sensor.bresser51_wind_speed') != 'unknown' }}"

      # Wind speed in Km/h, for convenience
      - name: Bresser51 Wind Speed Kmh
        unique_id: bresser51_wind_speed_kmh
        state: |
          {{ ( 3.6 * (states('sensor.bresser51_wind_speed') | float) ) | round(1) }}
        availability: "{{ states('sensor.bresser51_wind_speed') != 'unknown' }}"
        unit_of_measurement: "km/h"
        icon: mdi:weather-windy

      # Combined, for convenience
      - name: Bresser51 Wind and Speed
        unique_id: bresser51_wind_and_speed
        state: >-
          {{ states('sensor.bresser51_wind_direction_name') }}
          {{ states('sensor.bresser51_wind_beaufort') }}
        availability: "{{ states('sensor.bresser51_wind_speed') != 'unknown' }}"
        icon: mdi:weather-windy

      # Wind Chill (Feels like) temperature.
      # JAG/TI formula.
      # Correction of 1.5 is for 1.5m level measurement of the wind
      # speed instead of the required 10m.
      - name: Bresser51 Wind Chill
        state: |
          {% set t1 = states('sensor.bresser51_temperature')|float %}
          {% set t2 = 1.5 * states('sensor.bresser51_wind_speed')|float %}
          {% set chill = (13.12 + 0.6215 * t1 + ( 0.4867 * t1 - 13.96 ) * t2 ** 0.16) %}
          {% if ( chill > t1 ) %}{% set chill = t1 %}{% endif %}
          {{ chill|round(1) }}
        availability: >-
          {{ states('sensor.bresser51_wind_speed') != 'unknown'
             and
             states('sensor.bresser51_temperature') != 'unknown' }}
        unit_of_measurement: "°C"
        icon: mdi:thermometer

      - name: Bresser51 Rain
        unique_id: bresser51_rain
        # Note: sensor.bresser51_rain_unadjusted often returns insane
        # values. If so, do not update but just return the current
        # value of this sensor (provided it is sane :)).
        # Check for OOB values:
        # SELECT to_timestamp(last_updated_ts) as "time",
        #        state, entity_id
        #   FROM states
        #   WHERE entity_id like 'sensor.bresser51_rain%'
        #         AND NOT state = 'unavailable'
        #         AND NOT state = 'unknown'
        #         AND abs(state::float) > 2000
        # ORDER BY 1 desc;
        state: |
          {% if states('sensor.bresser51_rain_unadjusted')|float|abs > 30000 %}
          {% if states('sensor.bresser51_rain')|float|abs < 30000 %}
          {{ states('sensor.bresser51_rain') }}
          {% else %}
          unavailable
          {% endif %}
          {% else %}
          {{ ( states('sensor.bresser51_rain_unadjusted') | float )
             +
             ( states('sensor.bresser51_rain_offset') | float ) }}
          {% endif %}
        availability: "{{ states('sensor.bresser51_rain_unadjusted') != 'unknown' }}"
        state_class: total_increasing
        unit_of_measurement: "mm"
        device_class: precipitation
        icon: mdi:weather-rainy

      - name: Bresser51 Rain Earliest
        unique_id: bresser51_rain_earliest
        unit_of_measurement: mm
        device_class: precipitation
        icon: mdi:weather-rainy
        state: "{{ states('input_number.bresser51_rain_earliest') | float }}"

      # Sensor corresponding to the input_number for rain offset.
      - name: Bresser51 Rain Offset
        unique_id: bresser51_rain_offset
        unit_of_measurement: mm
        device_class: precipitation
        icon: mdi:weather-rainy
        state: "{{ states('input_number.bresser51_rain_offset') | float }}"

      # Rain (last hour);
      - name: Bresser51 Rain 1H
        unique_id: bresser51_rain_1h
        state_class: measurement
        device_class: precipitation
        unit_of_measurement: "mm"
        icon: mdi:weather-rainy
        state: |
          {% set x = states('sensor.bresser51_db_rain_1h') %}
          {% if x == "unknown" %}
          {% set x = states('sensor.bresser51_rain_earliest') %}
          {% endif %} 
          {{ ((states('sensor.bresser51_rain') | float) - ( x | float) ) | round(1) }} 

      # Rain (last 24 hours);
      - name: Bresser51 Rain 24H
        unique_id: bresser51_rain_24h
        state_class: measurement
        unit_of_measurement: "mm"
        device_class: precipitation
        icon: mdi:weather-rainy
        state: |
          {% set x = states('sensor.bresser51_db_rain_24h') %}
          {% if x == "unknown" %}
          {% set x = states('sensor.bresser51_rain_earliest') %}
          {% endif %}
          {{ ((states('sensor.bresser51_rain') | float) - ( x | float) ) | round(1) }} 

      # Rain (last 168 hours (week));
      - name: Bresser51 Rain 168H
        unique_id: bresser51_rain_168h
        state_class: measurement
        unit_of_measurement: "mm"
        device_class: precipitation
        icon: mdi:weather-rainy
        state: |
          {% set x = states('sensor.bresser51_db_rain_168h') %}
          {% if x == "unknown" %}
          {% set x = states('sensor.bresser51_rain_earliest') %}
          {% endif %} 
          {{ ((states('sensor.bresser51_rain') | float) - ( x | float) ) | round(1) }} 

      # Use the temperature/humidity as a replacement for the old outside
      # meters.

      - name: Buiten Temperature
        unique_id: buiten_temperature
        state: "{{ states('sensor.bresser51_temperature') }}"
        availability: "{{ states('sensor.bresser51_temperature') != 'unknown' }}"
        unit_of_measurement: °C
        device_class: temperature

      - name: Buiten Humidity
        unique_id: buiten_humidity
        unit_of_measurement: "%"
        device_class: humidity
        state: "{{ states('sensor.bresser51_humidity') }}"
        availability: "{{ states('sensor.bresser51_humidity') != 'unknown' }}"

automation:

[% automation %]

  # When the rain 168H value changes, remember it.
  - id: Automation__bresser51_save_earliest_rain_value
    alias: Save Bresser51 Earliest Rain Value
    description: ''
    trigger:
      - platform: state
        entity_id:
          - sensor.bresser51_db_rain_168h
    condition:
      not:
        or:
          - condition: state
            entity_id: sensor.bresser51_db_rain_168h
            state: unknown
          - condition: state
            entity_id: sensor.bresser51_db_rain_168h
            state: unavailable
          - condition: state
            entity_id: sensor.bresser51_db_rain_168h
            state: ''
    action:
      - service: input_number.set_value
        data:
          value: "{{ states('sensor.bresser51_db_rain_168h') }}"
        target:
          entity_id: input_number.bresser51_rain_earliest
    mode: single

# Exclude some fast changing (and less relevant) sensors from the
# LogBook.

logbook:
  exclude:
    entities:
      - sensor.bresser51_time
    entity_globs:
      - sensor.bresser51_wind*

sensor:

  # Must keep an eye on the 1h stats. Not sure if they are correct.
  - platform: statistics
    entity_id: sensor.bresser51_rain
    state_characteristic: change
    name: Bresser51 Rain Stats Hourly
    unique_id: bresser51_rain_stats_hourly
    keep_last_sample: true
    sampling_size: 10
    precision: 1
    max_age:
      hours: 1

  - platform: statistics
    entity_id: sensor.bresser51_rain
    state_characteristic: change
    name: Bresser51 Rain Stats Daily
    unique_id: bresser51_rain_stats_daily
    keep_last_sample: true
    precision: 1
    max_age:
      days: 1

  - platform: statistics
    entity_id: sensor.bresser51_rain
    state_characteristic: change
    name: Bresser51 Rain Stats Weekly
    unique_id: bresser51_rain_stats_weekly
    keep_last_sample: true
    precision: 1
    max_age:
      days: 7

  - platform: statistics
    entity_id: sensor.bresser51_rain
    state_characteristic: change
    name: Bresser51 Rain Stats Monthly
    unique_id: bresser51_rain_stats_monthly
    keep_last_sample: true
    precision: 1
    max_age:
      days: 30

