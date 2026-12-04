require "application_system_test_case"
include Warden::Test::Helpers

class ResponsesFlowTest < BrowserSystemTestCase
  setup do
    @user = FactoryBot.create(:user)
    login_as @user, scope: :user
  end

  test "complete happy path: login -> create questionnaire -> submit response" do
    # 1. Create questionnaire as logged in user
    visit questionnaires_url
    assert_selector "h1", text: "Questionnaires"

    # 2. Create a questionnaire with questions
    title = "Test Questionnaire #{SecureRandom.hex(4)}"
    visit new_questionnaire_path
    assert_selector "h1", text: "New Questionnaire"
    assert_selector "h3", text: "Step 1."

    fill_in "Title", with: title
    click_on "Add questions"

    # Turbo form submission is async; wait for the questionnaire to be created
    questionnaire = nil
    10.times do
      questionnaire = Questionnaire.find_by(title: title)
      break if questionnaire
      sleep 0.5
    end
    raise "Questionnaire '#{title}' was not created" if questionnaire.nil?
    visit questionnaire_path(questionnaire)
    assert_selector "h1", text: title
    assert_selector "button", text: "Questions"
    click_on "Questions"
    assert_selector ".btn", text: "Add Question"

    # Add a single line text question
    click_on "Add Question"
    assert_selector "h3", text: "New Question"
    fill_in "Question text", with: "What is your favorite color?"
    select "Single line", from: "Answer type"
    click_on "Save Question"

    # Add a true/false question (uses True/False labels)
    click_on "Add Question"
    fill_in "Question text", with: "Do you like pizza?"
    select "True false", from: "Answer type"
    click_on "Save Question"

    # Add a multiple choice question - need to select type first, then fill choices
    click_on "Add Question"
    fill_in "Question text", with: "What is your age group?"
    select "Multiple choice single", from: "Answer type"
    # Wait for choices field to appear (Stimulus controller)
    assert_selector "textarea#question_choices", visible: true
    fill_in "Choices", with: "Under 18\n18-25\n26-35\n36-50\nOver 50"
    click_on "Save Question"

    # Verify questions were created
    assert_text "What is your favorite color?"
    assert_text "Do you like pizza?"
    assert_text "What is your age group?"

    # 3. Submit response while logged in
    questionnaire = Questionnaire.find_by(title: title)
    visit new_questionnaire_response_path(questionnaire)
    assert_selector "h1", text: title
    assert_selector "input#response_name"

    fill_in "Name", with: "Test User"
    fill_in "What is your favorite color?", with: "Blue"
    choose "True", allow_label_click: true  # for true/false question
    choose "26-35", allow_label_click: true  # for multiple choice

    click_on "Submit Reponse"

    # Redirect to response show page (logged in owner)
    assert_selector "h1", text: title
    assert_text "Question 1."
    assert_text "What is your favorite color?"
    assert_text "Blue"
    assert_text "Question 2."
    assert_text "Do you like pizza?"
    assert_text "True"
    assert_text "Question 3."
    assert_text "What is your age group?"
    assert_text "26-35"

    # Verify response appears in index
    visit questionnaire_responses_path(questionnaire)
    assert_text "Test User"
  end

  test "logged in user can submit response to own questionnaire" do
    # Create questionnaire
    title = "My Questionnaire #{SecureRandom.hex(4)}"
    visit new_questionnaire_path
    assert_selector "h1", text: "New Questionnaire"
    fill_in "Title", with: title
    click_on "Add questions"
    # Turbo form submission is async; wait for the questionnaire to be created
    questionnaire = nil
    10.times do
      questionnaire = Questionnaire.find_by(title: title)
      break if questionnaire
      sleep 0.5
    end
    raise "Questionnaire '#{title}' was not created" if questionnaire.nil?
    visit questionnaire_path(questionnaire)
    assert_selector "h1", text: title
    assert_selector "button", text: "Questions"
    click_on "Questions"
    click_on "Add Question"
    fill_in "Question text", with: "Test question?"
    select "Single line", from: "Answer type"
    click_on "Save Question"

    # Submit response while logged in
    questionnaire = Questionnaire.find_by(title: title)
    visit new_questionnaire_response_path(questionnaire)

    assert_selector "input#response_name"
    fill_in "Name", with: "Me"
    fill_in "Test question?", with: "My answer"
    click_on "Submit Reponse"

    # Wait for redirect to response show page
    assert_selector "h1", text: title

    # Verify response show page content
    assert_text "Question 1."
    assert_text "Test question?"
    assert_text "My answer"
  end
end
