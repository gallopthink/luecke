# JSON fields in SQL for both databases: SQLite (the owner's Mac) has json_extract, Postgres (Render) the ->> operator. The SQLite form
# alone stopped the Render deploy of 2026-12-31 ("function json_extract(json, unknown) does not exist").
module JsonSql
  module_function

  def postgres? = ActiveRecord::Base.connection.adapter_name.match?(/postg/i)

  # the text value of col.key
  def field(col, key) = postgres? ? "(#{col}->>'#{key}')" : "json_extract(#{col}, '$.#{key}')"

  # the length of the array col.key
  def array_length(col, key) = postgres? ? "json_array_length(#{col}->'#{key}')" : "json_array_length(json_extract(#{col}, '$.#{key}'))"
end
