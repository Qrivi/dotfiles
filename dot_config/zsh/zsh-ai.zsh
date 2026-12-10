# ~/.config/zsh/ai.zsh

# --- Configuration ---

export ZSH_AI_PROVIDER="gemini" # or custom but Apple on-device AI pretty bad
export ZSH_AI_GEMINI_MODEL="gemini-3.5-flash-lite"

export ZSH_AI_PROMPT_EXTEND="Prefer rg over grep, fd over find, and bat over cat."

# --- Apple Foundation Models ---

_zsh_ai_query_custom() {
    local query="${1-}"
    local system_prompt payload response result

    # Extend zsh-ai's system prompt and shell context.
    system_prompt="You are an expert macOS zsh command generator.
    Convert the user's request into the simplest correct shell command.
    Output only the command, without Markdown or explanations.
    Use standard CLI tools and valid syntax.
    Never invent paths, files, options, or commands.
    Do not use sudo unless explicitly requested.
    ${ZSH_AI_PROMPT_EXTEND}

    Context:
    $(_zsh_ai_build_context)"

    # Create a non-streaming request.
    payload=$(jq -n \
        --arg system "$system_prompt" \
        --arg user "$query" \
        '{
            model: "system",
            stream: false,
            messages: [
                {role: "system", content: $system},
                {role: "user", content: $user}
            ]
        }'
    ) || {
        print -r -- "Error: Failed to build request."
        return 1
    }

    # Query Apple's local model.
    response=$(curl -fsS --max-time 60 \
        http://127.0.0.1:1976/v1/chat/completions \
        -H 'Content-Type: application/json' \
        -d "$payload" 2>/dev/null
    ) || {
        print -r -- "Error: Cannot reach fm serve."
        return 1
    }

    # Extract the generated command.
    result=$(print -r -- "$response" |
        jq -r '.choices[0].message.content // empty'
    ) || {
        print -r -- "Error: Invalid response from fm serve."
        return 1
    }

    if [[ -z "$result" ]]; then
        print -r -- "Error: No command generated."
        return 1
    fi

    # Remove Markdown code fences, if present.
    result=$(print -r -- "$result" |
        sed '/^```[a-zA-Z]*$/d')

    # Return the command without executing it.
    print -r -- "$result"
}

# --- Provider switching ---

ai-provider() {
    case "$1" in
        apple)
            export ZSH_AI_PROVIDER="custom"
            ;;
        gemini)
            export ZSH_AI_PROVIDER="gemini"
            ;;
        *)
            print "Usage: ai-provider {apple|gemini}"
            return 1
            ;;
    esac

    print "AI provider: $1"
}
