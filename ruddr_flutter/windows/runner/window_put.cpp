#include "window_put.h"

#include <utility>

WindowPut::WindowPut(PutWindow window) : window_(std::move(window)) {}

void WindowPut::Put(const Edges& place) {
  given_ = place;
  window_.stand(place);
  if (window_.told_its_scale()) given_.reset();
}

void WindowPut::Rescaled(const Edges& suggested) {
  const Edges place =
      window_.maximized() ? suggested : given_.value_or(suggested);
  given_.reset();
  window_.stand(place);
}
