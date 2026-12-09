---
layout: default
permalink: /blog/zh/
title: 随想
lang: zh
nav: false
nav_order: 1
pagination:
  enabled: true
  collection: posts
  locale: zh
  permalink: /page/:num/
  per_page: 5
  sort_field: date
  sort_reverse: true
  trail:
    before: 1 # The number of links before the current page
    after: 3 # The number of links after the current page
---

{% include blog_list.liquid %}
