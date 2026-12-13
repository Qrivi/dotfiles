---
name: jira-ticket-writing
description: Draft or refine Jira issue titles and descriptions for stories, improvements, and bugs. Use when asked to write up a Jira ticket, including one created after implementation.
---

# Jira ticket writing

Write a short, action-led title that captures the outcome. For bugs, name the observable failure and the affected context. Jira already displays the issue key, so keep it out of the title by default.

Use the ticket's language. Ground the description in the reported problem, the agreed scope, or the work already completed. Keep acceptance criteria observable and cover the behavior that matters in review.

Use this structure for the description.

~~~markdown
**As a** [affected user or role]  
**I want** [capability or outcome]  
**So that** [benefit]

---

[Briefly explain the problem, context, and proposed outcome.]

### Acceptance criteria

- [Observable condition that can be verified.]
~~~

For bugs, insert a `### Steps to reproduce` section after the general description and before acceptance criteria. Include relevant preconditions and number the actions in order. Follow the steps with **Actual result** and **Expected result**. Flag missing details that affect reproducibility. Use that section for bugs only.

When asked what a ticket should say, return the title and a description ready to paste into Jira.
