{# Snapshot timestamps are dates (the date of the station list copy), so the close-out time of
   a station that disappears from the list is a date too. #}
{% macro duckdb__snapshot_get_time() -%}
    current_date
{%- endmacro %}
