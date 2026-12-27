{#
    dbt_project/macros/trader_cumul_pivot.sql
#}

{#
  Macro: trader_cumul_pivot
  Purpose: Emits the per-trader column block of a wide matrix where each cell is
           the running total of the trader's own values up to that row. One
           generated column per trader, named from trader_column_names.

  SUM(SUM(...)) is deliberate: the inner SUM is the group aggregate over the
  joined rows, the outer SUM is the window over the grouped output.

  The CASE guard cuts the curve at the trader's last position. Without it the
  window carries the final total forward through the trailing empty rows, which
  draws a flat shelf that reads as if the trader kept trading. Rows where the
  trader has no position are NULL instead.

  For a right-aligned matrix the guard is a no-op: the empty rows are leading,
  so the running total is already NULL there.

  Parameters:
    traders:    rows from int_trader_position_sequence, ordered like col_names.
    col_names:  generated column names.
    value_expr: expression producing the cell value.
    order_expr: window ordering, normally the spine column.
#}
{% macro trader_cumul_pivot(traders, col_names, value_expr, order_expr) %}
    {%- for trader in traders %},
    CASE
        WHEN SUM(CASE WHEN trader_id = '{{ trader['trader_id'] }}' THEN {{ value_expr }} END) IS NULL
        THEN NULL
        ELSE SUM(
            SUM(CASE WHEN trader_id = '{{ trader['trader_id'] }}' THEN {{ value_expr }} END)
        ) OVER (ORDER BY {{ order_expr }})
    END AS "{{ col_names[loop.index0] }}"
    {%- endfor %}
{% endmacro %}
