class ContactsImportJob < ApplicationJob
  def perform(account, path)
    rows = Contacts::Reader.new(path).rows
    attributes_list = Contacts::Transformer.new.call(rows)
    Contacts::Writer.new.call(attributes_list, account)
  end
end
