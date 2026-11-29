# The language of the word popovers ("en", "fr"); nil = no popovers.
class AddTranslationLanguageToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :translation_language, :string, limit: 2
  end
end
