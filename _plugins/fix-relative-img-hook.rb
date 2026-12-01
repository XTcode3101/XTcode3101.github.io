#!/usr/bin/env ruby
#
# Rewrite relative image paths (../assets/img/posts/) used for local Obsidian/VS Code
# preview into root-relative /assets/img/posts/ before Jekyll renders posts.

Jekyll::Hooks.register :posts, :pre_render do |post|
  next unless post.content

  post.content = post.content.gsub('](../assets/img/posts/', '](/assets/img/posts/')
end
