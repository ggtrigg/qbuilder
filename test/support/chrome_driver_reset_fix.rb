# Fix for "invalid argument: * is not a valid URL" with Chrome 158+.
#
# Capybara 3.40.0's ChromeDriver#reset! calls the Chrome DevTools Protocol
# command `Storage.clearDataForOrigin` with `origin: '*'` (see
# capybara/selenium/driver_specializations/chrome_driver.rb). Chrome 158+
# rejects `'*'` as an invalid origin, so every browser-based system test
# errors during `after_teardown` (Capybara#reset_sessions!).
#
# Work around the missing upstream fix by capturing the page origin before
# navigating to `about:blank` and passing that real origin to the CDP call.
module ChromeDriverResetOriginFix
  def reset!
    return unless @browser

    switch_to_window(window_handles.first)
    window_handles.slice(1..).each { |win| close_window(win) }
    return super if chromedriver_version < 73

    timer = Capybara::Helpers.timer(expire_in: 10)
    begin
      clear_storage unless uniform_storage_clear?
      origin = current_url
      @browser.navigate.to("about:blank")
      wait_for_empty_page(timer)
    rescue *unhandled_alert_errors
      accept_unhandled_reset_alert
      retry
    end

    return if origin.nil? || origin.start_with?("about:")

    uri = URI(origin)
    execute_cdp("Storage.clearDataForOrigin",
                origin: "#{uri.scheme}://#{uri.host}:#{uri.port}",
                storageTypes: storage_types_to_clear)
  end
end

Capybara::Selenium::Driver::ChromeDriver.prepend(ChromeDriverResetOriginFix)
