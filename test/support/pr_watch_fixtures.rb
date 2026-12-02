# frozen_string_literal: true

# GraphQL pages shaped like the ones `gh api graphql` returns to pr_watch.rb.
module PrWatchFixtures
  URL = "https://github.com/acme/app/pull/1"

  def page(*nodes)
    [{ "viewer" => { "login" => "me" }, "search" => { "pageInfo" => { "hasNextPage" => false }, "nodes" => nodes } }]
  end

  def note(id, login, extra = {})
    { "id" => id, "url" => "#{URL}##{id}", "author" => { "login" => login } }.merge(extra)
  end

  # rubocop:disable Metrics/ParameterLists, Naming/MethodParameterName
  def pr(url: URL, ci: "SUCCESS", checks: [], mergeable: "MERGEABLE", decision: nil, head: "a1", head_author: "me",
         comments: [], reviews: [], threads: [])
    commit = { "oid" => head, "author" => { "user" => head_author && { "login" => head_author } },
               "statusCheckRollup" => ci && { "state" => ci, "contexts" => { "nodes" => checks } } }
    { "url" => url, "title" => "Fix it", "isDraft" => false, "mergeable" => mergeable, "reviewDecision" => decision,
      "repository" => { "nameWithOwner" => "acme/app" }, "comments" => { "nodes" => comments },
      "reviews" => { "nodes" => reviews },
      "reviewThreads" => { "nodes" => threads.map { |c| { "comments" => { "nodes" => c } } } },
      "commits" => { "nodes" => [{ "commit" => commit }] } }
  end
  # rubocop:enable Metrics/ParameterLists, Naming/MethodParameterName
end
