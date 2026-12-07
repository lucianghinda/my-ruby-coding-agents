module Contacts
  class Writer
    def call(attributes_list, account)
      attributes_list.each do |attributes|
        contact = account.contacts.find_or_initialize_by(email: attributes[:email])
        contact.update!(attributes.except(:email))
      end
    end
  end
end
