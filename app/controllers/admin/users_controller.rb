module Admin
  class UsersController < BaseController
    load_and_authorize_resource

    def index
      @users = @users.alphabetical
    end

    def new
    end

    def create
      if @user.save
        redirect_to admin_users_path, notice: "User created."
      else
        render :new, status: :unprocessable_content
      end
    end

    def edit
    end

    def update
      if @user.update(user_params)
        redirect_to admin_users_path, notice: "User updated."
      else
        render :edit, status: :unprocessable_content
      end
    end

    def destroy
      if @user == current_user
        redirect_to admin_users_path, alert: "You can't delete yourself.", status: :see_other
      elsif @user.destroy
        redirect_to admin_users_path, notice: "User deleted.", status: :see_other
      else
        redirect_to admin_users_path, alert: @user.errors.full_messages.to_sentence, status: :see_other
      end
    end

    private

    def user_params
      permitted = params.expect(user: [ :name, :email_address, :password, :password_confirmation, (:role if current_user.admin?) ].compact)
      permitted.delete(:password) if permitted[:password].blank? && @user&.persisted?
      permitted.delete(:password_confirmation) unless permitted.key?(:password)
      permitted
    end
  end
end
