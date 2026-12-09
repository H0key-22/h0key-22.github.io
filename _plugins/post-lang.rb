# Gives every post a language (default "en") and mirrors it to `locale`,
# which jekyll-paginate-v2 uses to build one blog list per language.
Jekyll::Hooks.register :site, :post_read do |site|
  site.posts.docs.each do |post|
    post.data['lang'] ||= 'en'
    post.data['locale'] = post.data['lang']
  end
end
