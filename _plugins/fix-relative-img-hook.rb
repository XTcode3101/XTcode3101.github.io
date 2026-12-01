#!/usr/bin/env ruby
#
# 1. Rewrite relative image paths (../assets/img/posts/) used for local Obsidian/VS Code
#    preview into root-relative /assets/img/posts/ before Jekyll renders posts.
# 2. Rewrite sibling post links (./YYYY-MM-DD-....md) into their built Jekyll URLs.

Jekyll::Hooks.register :posts, :pre_render do |post|
  next unless post.content

  post.content = post.content.gsub('](../assets/img/posts/', '](/assets/img/posts/')

  posts_by_name = post.site.posts.docs.each_with_object({}) do |doc, map|
    map[File.basename(doc.path)] = doc.url
  end

  post.content = post.content.gsub(/\]\(\.\/([^)]+\.md)\)/) do |match|
    raw_name = Regexp.last_match(1)
    decoded_name = raw_name.gsub(/%([0-9A-Fa-f]{2})/) { [Regexp.last_match(1).hex].pack('C') }.force_encoding('UTF-8')
    target_url = posts_by_name[decoded_name] || posts_by_name[raw_name]
    target_url ? "](#{target_url})" : match
  end
end
