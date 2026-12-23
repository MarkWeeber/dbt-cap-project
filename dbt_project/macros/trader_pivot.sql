{# dbt_project/macros/trader_pivot.sql #}
{#
  Macro: trader_pivot
  Purpose: Emits the per-trader column block of a wide matrix. One generated
           column per trader, named from trader_column_names.

  trader_id is quoted because it is a VARCHAR column: an unquoted numeric
  literal relies on an implicit cast that silently yields NULL for a
  non-numeric id.

  Parameters:
    traders:     rows from stg_traders, ordered like col_names.
    col_names:   generated column names.
    aggregate:   SUM or MAX.
    value_expr:  expression producing the cell value.
    else_value:  emitted as the CASE ELSE branch. Pass '0' where every hour has
                 a row, omit it where an empty cell must stay NULL.
#}
{% macro trader_pivot(traders, col_names, aggregate, value_expr, else_value=none) %}
    {%- for trader in traders %},
    {{ aggregate }}(
        CASE WHEN trader_id = '{{ trader['trader_id'] }}'
             THEN {{ value_expr }}
             {%- if else_value is not none %} ELSE {{ else_value }}{% endif %}
        END
    ) AS "{{ col_names[loop.index0] }}"
    {%- endfor %}
{% endmacro %}