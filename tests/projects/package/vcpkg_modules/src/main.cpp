import vulkan;

int main() {
    vk::Extent2D size{640, 480};
    return size.width == 640 && size.height == 480 ? 0 : 1;
}
