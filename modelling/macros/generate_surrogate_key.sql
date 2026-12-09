{#
    File: modelling/macros/generate_surrogate_key.sql

    Purpose:
      Provide one project-owned macro for creating deterministic warehouse keys.

    How it works:
      1. A model calls generate_surrogate_key([...]).
      2. This macro delegates the hashing logic to dbt_utils.
      3. dbt-utils converts the supplied columns into a stable hash expression.

    Important:
      - Pass natural-key columns for a dimension key.
      - Pass the columns that define the row grain for a fact key.
      - Do not pass descriptive attributes that can change over time.
      - This creates a hash/string key, not an auto-increment integer.
#}

{% macro generate_surrogate_key(columns) %}

    {{ dbt_utils.generate_surrogate_key(columns) }}

{% endmacro %}
