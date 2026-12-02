import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../constants/app_constants.dart';
import '../models/listing_model.dart';
import '../models/user_model.dart';
import '../providers/auth_provider.dart';
import '../providers/listing_provider.dart';
import '../providers/locale_provider.dart';
import '../services/auth_service.dart';
import '../services/chat_service.dart';
import '../services/marketplace_extension_service.dart';
import '../screens/chat/chat_screen.dart';
import '../screens/listing/listing_detail_screen.dart';
import '../screens/listing/make_offer_dialog.dart';
import '../screens/profile/seller_profile_screen.dart';
import 'app_image_helper.dart';
import 'tiktok_video_player.dart';

class TikTokStyleFeed extends StatefulWidget {
  final VoidCallback onToggleToGrid;

  const TikTokStyleFeed({
    super.key,
    required this.onToggleToGrid,
  });

  @override
  State<TikTokStyleFeed> createState() => _TikTokStyleFeedState();
}

class _TikTokStyleFeedState extends State<TikTokStyleFeed>
    with SingleTickerProviderStateMixin {
  late PageController _pageController;
  late AnimationController _discAnimController;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    _discAnimController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 8),
    )..repeat();
  }

  @override
  void dispose() {
    _pageController.dispose();
    _discAnimController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<ListingProvider>(
      builder: (context, listingProvider, _) {
        final listings = listingProvider.listings;

        if (listingProvider.isLoading && listings.isEmpty) {
          return Container(
            color: Colors.black,
            child: const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(color: AppConstants.secondaryColor),
                  SizedBox(height: 16),
                  Text(
                    'Loading TikTok Marketplace Reels...',
                    style: TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                ],
              ),
            ),
          );
        }

        if (listings.isEmpty) {
          return Container(
            color: Colors.black,
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.movie_filter_outlined, size: 72, color: Colors.white38),
                  const SizedBox(height: 16),
                  const Text(
                    'No Reel Items Available',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'No listings in "${listingProvider.selectedCategory}". Be the first to showcase an item!',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white60, fontSize: 13),
                  ),
                  const SizedBox(height: 20),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppConstants.secondaryColor,
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                    ),
                    icon: const Icon(Icons.grid_view_rounded),
                    label: const Text('Switch to Grid View', style: TextStyle(fontWeight: FontWeight.bold)),
                    onPressed: widget.onToggleToGrid,
                  ),
                ],
              ),
            ),
          );
        }

        return Stack(
          children: [
            // Vertical Swipe Reels PageView
            PageView.builder(
              controller: _pageController,
              scrollDirection: Axis.vertical,
              itemCount: listings.length,
              physics: const BouncingScrollPhysics(),
              onPageChanged: (index) {
                if (index >= listings.length - 2 &&
                    listingProvider.hasMore &&
                    !listingProvider.isLoadingMore) {
                  listingProvider.fetchMoreListings();
                }
              },
              itemBuilder: (context, index) {
                return _TikTokListingCard(
                  key: ValueKey(listings[index].id),
                  listing: listings[index],
                  discAnimation: _discAnimController,
                );
              },
            ),

            // Top Floating Overlay: Category chips & View Toggle
            Positioned(
              top: MediaQuery.of(context).padding.top + 10,
              left: 12,
              right: 12,
              child: _buildTopOverlay(context, listingProvider),
            ),
          ],
        );
      },
    );
  }

  Widget _buildTopOverlay(BuildContext context, ListingProvider provider) {
    final locale = Provider.of<LocaleProvider>(context);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            // Menu Open Button with glassmorphism
            _buildGlassButton(
              icon: Icons.menu_rounded,
              tooltip: 'Menu Bar',
              onTap: () => Scaffold.of(context).openDrawer(),
            ),
            const SizedBox(width: 8),

            // Mode Toggle Pill: TikTok Feed vs Grid
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.55),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: Colors.white.withOpacity(0.2)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        decoration: BoxDecoration(
                          color: AppConstants.secondaryColor,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.play_arrow_rounded, color: Colors.black, size: 16),
                            SizedBox(width: 4),
                            Text(
                              'TikTok Feed',
                              style: TextStyle(
                                color: Colors.black,
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Expanded(
                      child: InkWell(
                        onTap: widget.onToggleToGrid,
                        borderRadius: BorderRadius.circular(20),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.grid_view_rounded, color: Colors.white70, size: 15),
                              SizedBox(width: 4),
                              Text(
                                'Grid Shop',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),

            // Language Toggle
            _buildGlassButton(
              text: locale.isAmharic ? '🇪🇹' : '🇺🇸',
              tooltip: 'Toggle Language',
              onTap: () => locale.toggleLanguage(),
            ),
          ],
        ),

        const SizedBox(height: 10),

        // Floating Horizontal Category Bar
        SizedBox(
          height: 32,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: AppConstants.categories.length,
            separatorBuilder: (ctx, i) => const SizedBox(width: 6),
            itemBuilder: (context, idx) {
              final cat = AppConstants.categories[idx];
              final isSelected = provider.selectedCategory == cat;

              return GestureDetector(
                onTap: () => provider.setCategory(cat),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? AppConstants.secondaryColor
                        : Colors.black.withOpacity(0.5),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isSelected
                          ? AppConstants.secondaryColor
                          : Colors.white.withOpacity(0.2),
                    ),
                  ),
                  child: Text(
                    cat,
                    style: TextStyle(
                      color: isSelected ? Colors.black : Colors.white,
                      fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                      fontSize: 11.5,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildGlassButton({
    IconData? icon,
    String? text,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.55),
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white.withOpacity(0.2)),
      ),
      child: IconButton(
        padding: EdgeInsets.zero,
        icon: icon != null
            ? Icon(icon, color: Colors.white, size: 20)
            : Text(text ?? '', style: const TextStyle(fontSize: 15)),
        tooltip: tooltip,
        onPressed: onTap,
      ),
    );
  }
}

class _TikTokListingCard extends StatefulWidget {
  final ListingModel listing;
  final Animation<double> discAnimation;

  const _TikTokListingCard({
    super.key,
    required this.listing,
    required this.discAnimation,
  });

  @override
  State<_TikTokListingCard> createState() => _TikTokListingCardState();
}

class _TikTokListingCardState extends State<_TikTokListingCard>
    with SingleTickerProviderStateMixin {
  late PageController _imageSliderController;
  int _currentImageIndex = 0;
  bool _isLiked = false;
  bool _showHeartAnim = false;
  Offset _heartPos = Offset.zero;
  late AnimationController _heartAnimController;
  late Animation<double> _heartScaleAnim;
  UserModel? _sellerUser;

  @override
  void initState() {
    super.initState();
    _imageSliderController = PageController();
    _heartAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _heartScaleAnim = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 0.0, end: 1.3).chain(CurveTween(curve: Curves.easeOutBack)), weight: 50),
      TweenSequenceItem(tween: Tween(begin: 1.3, end: 1.0).chain(CurveTween(curve: Curves.easeIn)), weight: 30),
      TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.0).chain(CurveTween(curve: Curves.easeInCubic)), weight: 20),
    ]).animate(_heartAnimController);

    _loadSellerProfile();
  }

  Future<void> _loadSellerProfile() async {
    try {
      final user = await AuthService().getUserProfile(widget.listing.sellerId);
      if (mounted && user != null) {
        setState(() {
          _sellerUser = user;
        });
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _imageSliderController.dispose();
    _heartAnimController.dispose();
    super.dispose();
  }

  void _triggerDoubleTapLike(TapDownDetails details) {
    setState(() {
      _showHeartAnim = true;
      _heartPos = details.localPosition;
    });

    final auth = Provider.of<AuthProvider>(context, listen: false);
    final user = auth.userModel;
    if (user != null && !_isLiked) {
      MarketplaceExtensionService().toggleFavorite(
        uid: user.uid,
        listingId: widget.listing.id,
        isCurrentlyFavorite: _isLiked,
      );
      setState(() {
        _isLiked = true;
      });
    }

    _heartAnimController.forward(from: 0.0).then((_) {
      if (mounted) {
        setState(() {
          _showHeartAnim = false;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final listing = widget.listing;
    final currencyFormatter = NumberFormat.currency(
      symbol: AppConstants.currencySymbol,
      decimalDigits: 0,
    );
    final auth = Provider.of<AuthProvider>(context);
    final currentUser = auth.userModel;
    final isFavorite = currentUser != null && currentUser.favorites.contains(listing.id);
    _isLiked = isFavorite;

    final totalSlides = (listing.hasVideo ? 1 : 0) + listing.images.length;

    return GestureDetector(
      onDoubleTapDown: _triggerDoubleTapLike,
      onDoubleTap: () {},
      child: Stack(
        fit: StackFit.expand,
        children: [
          // 1. Full-Bleed Media (Video Reel + Photos)
          if (totalSlides > 0)
            PageView.builder(
              controller: _imageSliderController,
              itemCount: totalSlides,
              onPageChanged: (idx) {
                setState(() {
                  _currentImageIndex = idx;
                });
              },
              itemBuilder: (context, slideIdx) {
                if (listing.hasVideo && slideIdx == 0) {
                  return TikTokVideoPlayer(videoUrl: listing.videoUrl!);
                }
                final imgIdx = listing.hasVideo ? slideIdx - 1 : slideIdx;
                return AppImageHelper.buildImage(
                  imageUrl: listing.images[imgIdx],
                  fit: BoxFit.cover,
                  placeholder: Container(
                    color: const Color(0xFF111827),
                    child: const Center(
                      child: CircularProgressIndicator(color: AppConstants.secondaryColor),
                    ),
                  ),
                );
              },
            )
          else
            Container(
              color: const Color(0xFF1E293B),
              child: const Center(
                child: Icon(Icons.inventory_2_outlined, size: 80, color: Colors.white24),
              ),
            ),

          // 2. Cinematic Gradient Overlays (Top & Bottom Vignettes)
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.black.withOpacity(0.65),
                      Colors.transparent,
                      Colors.transparent,
                      Colors.black.withOpacity(0.88),
                    ],
                    stops: const [0.0, 0.22, 0.55, 1.0],
                  ),
                ),
              ),
            ),
          ),

          // 3. Multi-slide indicator dots (video + photos)
          if (totalSlides > 1)
            Positioned(
              top: MediaQuery.of(context).padding.top + 114,
              left: 0,
              right: 0,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(
                  totalSlides,
                  (dotIdx) => Container(
                    margin: const EdgeInsets.symmetric(horizontal: 2.5),
                    width: _currentImageIndex == dotIdx ? 16 : 6,
                    height: 5,
                    decoration: BoxDecoration(
                      color: _currentImageIndex == dotIdx
                          ? AppConstants.secondaryColor
                          : Colors.white.withOpacity(0.4),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
              ),
            ),

          // 4. Bursting Double-Tap Heart Animation
          if (_showHeartAnim)
            Positioned(
              left: _heartPos.dx - 50,
              top: _heartPos.dy - 50,
              child: ScaleTransition(
                scale: _heartScaleAnim,
                child: const Icon(
                  Icons.favorite_rounded,
                  color: Colors.redAccent,
                  size: 100,
                  shadows: [
                    Shadow(color: Colors.black54, blurRadius: 20),
                  ],
                ),
              ),
            ),

          // 5. Right Action Sidebar (Bounded below top overlay so it never collides with header)
          Positioned(
            top: MediaQuery.of(context).padding.top + 104,
            bottom: 16,
            right: 10,
            child: Align(
              alignment: Alignment.bottomCenter,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.bottomCenter,
                child: _buildRightActionRail(
                  context,
                  listing,
                  isFavorite,
                  currentUser,
                ),
              ),
            ),
          ),

          // 6. Bottom Information Card (Left-Aligned overlay cleanly separated from rail & nav bar)
          Positioned(
            left: 14,
            right: 78,
            bottom: 16,
            child: _buildBottomInfoCard(context, listing, currencyFormatter),
          ),
        ],
      ),
    );
  }

  void _openSellerProfile(BuildContext context, ListingModel listing, UserModel? seller) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SellerProfileScreen(
          sellerId: listing.sellerId,
          initialSeller: seller,
        ),
      ),
    );
  }

  Widget _buildRightActionRail(
    BuildContext context,
    ListingModel listing,
    bool isFavorite,
    UserModel? currentUser,
  ) {
    final effectiveSeller =
        (currentUser != null && currentUser.uid == listing.sellerId)
            ? currentUser
            : _sellerUser;
    final hasPhoto =
        effectiveSeller?.photoUrl != null && effectiveSeller!.photoUrl!.trim().isNotEmpty;
    final initialLetter =
        (effectiveSeller?.name.isNotEmpty == true ? effectiveSeller!.name[0] : 'S')
            .toUpperCase();
    final isOwnListing = currentUser?.uid == listing.sellerId;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Seller Profile Avatar (opens SellerProfileScreen - or own storefront profile)
        GestureDetector(
          onTap: () => _openSellerProfile(context, listing, effectiveSeller),
          child: Stack(
            alignment: Alignment.bottomCenter,
            children: [
              Container(
                margin: const EdgeInsets.only(bottom: 7),
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: AppConstants.secondaryColor, width: 2),
                ),
                child: CircleAvatar(
                  radius: 20,
                  backgroundColor: AppConstants.primaryColor,
                  backgroundImage: hasPhoto
                      ? AppImageHelper.getImageProvider(effectiveSeller.photoUrl!)
                      : null,
                  child: !hasPhoto
                      ? Text(
                          initialLetter,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                            fontSize: 16,
                          ),
                        )
                      : null,
                ),
              ),
              Positioned(
                bottom: 0,
                child: Container(
                  padding: const EdgeInsets.all(2.5),
                  decoration: BoxDecoration(
                    color: isOwnListing ? AppConstants.primaryColor : Colors.redAccent,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 1),
                  ),
                  child: Icon(
                    isOwnListing ? Icons.person_rounded : Icons.storefront_rounded,
                    color: Colors.white,
                    size: 11,
                  ),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 12),

        // ❤️ Like / Favorite Button
        _buildRailButton(
          icon: isFavorite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
          iconColor: isFavorite ? Colors.redAccent : Colors.white,
          label: isFavorite ? 'Saved' : 'Like',
          onTap: () {
            final auth = Provider.of<AuthProvider>(context, listen: false);
            final user = auth.userModel;
            if (user != null) {
              MarketplaceExtensionService().toggleFavorite(
                uid: user.uid,
                listingId: listing.id,
                isCurrentlyFavorite: isFavorite,
              );
            } else {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Please sign in to save favorites')),
              );
            }
          },
        ),

        const SizedBox(height: 10),

        // 💬 Direct Bargain Chat
        _buildRailButton(
          icon: Icons.chat_bubble_rounded,
          iconColor: Colors.white,
          label: 'Chat',
          onTap: () async {
            final auth = Provider.of<AuthProvider>(context, listen: false);
            final user = auth.userModel;
            if (user == null) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Sign in to chat with the seller')),
              );
              return;
            }
            _sellerUser ??= await AuthService().getUserProfile(listing.sellerId);
            if (_sellerUser != null && context.mounted) {
              final chatId = await ChatService().startOrGetChat(
                currentUser: user,
                otherUser: _sellerUser!,
              );
              if (context.mounted) {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => ChatScreen(chatId: chatId, otherUser: _sellerUser!),
                  ),
                );
              }
            }
          },
        ),

        const SizedBox(height: 10),

        // 🤝 Make Offer / Bargain Sheet
        _buildRailButton(
          icon: Icons.handshake_rounded,
          iconColor: AppConstants.secondaryColor,
          label: 'Offer',
          onTap: () async {
            final auth = Provider.of<AuthProvider>(context, listen: false);
            final user = auth.userModel;
            if (user == null) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Sign in to make an offer')),
              );
              return;
            }
            if (user.uid == listing.sellerId) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('This is your own listing')),
              );
              return;
            }
            _sellerUser ??= await AuthService().getUserProfile(listing.sellerId);
            if (_sellerUser != null && context.mounted) {
              showDialog(
                context: context,
                builder: (_) => MakeOfferDialog(
                  listing: listing,
                  currentUser: user,
                  seller: _sellerUser!,
                ),
              );
            }
          },
        ),

        const SizedBox(height: 10),

        // 📞 One-Tap Phone Call
        if (listing.sellerPhone != null && listing.sellerPhone!.isNotEmpty) ...[
          _buildRailButton(
            icon: Icons.phone_rounded,
            iconColor: const Color(0xFF10B981),
            label: 'Call',
            onTap: () => MarketplaceExtensionService().launchPhoneCall(listing.sellerPhone!),
          ),
          const SizedBox(height: 10),
        ],

        // ✈️ Telegram Quick Connect
        if (listing.sellerTelegram != null && listing.sellerTelegram!.isNotEmpty) ...[
          _buildRailButton(
            icon: Icons.send_rounded,
            iconColor: const Color(0xFF38BDF8),
            label: 'Telegram',
            onTap: () => MarketplaceExtensionService().launchTelegram(listing.sellerTelegram!),
          ),
          const SizedBox(height: 10),
        ],

        // 📤 Share to Socials / Friends
        _buildRailButton(
          icon: Icons.share_rounded,
          iconColor: Colors.white,
          label: 'Share',
          onTap: () {
            final currencyFormat = NumberFormat.currency(symbol: AppConstants.currencySymbol, decimalDigits: 0);
            final text = '🛍️ ${listing.title} for ${currencyFormat.format(listing.price)} on EthioConnect Marketplace! Check it out: https://ethioconnect.et/listing/${listing.id}';
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Link copied to clipboard!\n"$text"'),
                backgroundColor: const Color(0xFF0F172A),
                duration: const Duration(seconds: 3),
              ),
            );
          },
        ),

        const SizedBox(height: 12),

        // 🎵 Spinning TikTok Vinyl Disc Motif
        RotationTransition(
          turns: widget.discAnimation,
          child: Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFF1E293B),
              border: Border.all(color: Colors.white54, width: 2),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.5),
                  blurRadius: 8,
                ),
              ],
            ),
            child: const Center(
              child: Text('🇪🇹', style: TextStyle(fontSize: 16)),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildRailButton({
    required IconData icon,
    required Color iconColor,
    required String label,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.black.withOpacity(0.42),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white.withOpacity(0.18)),
            ),
            child: Icon(icon, color: iconColor, size: 22),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              shadows: [
                Shadow(color: Colors.black87, blurRadius: 4),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomInfoCard(
    BuildContext context,
    ListingModel listing,
    NumberFormat currencyFormatter,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        // Seller handle & verification (tap to open seller profile)
        GestureDetector(
          onTap: () => _openSellerProfile(context, listing, _sellerUser),
          child: Row(
            children: [
              Text(
                '@${_sellerUser?.name.replaceAll(" ", "").toLowerCase() ?? "seller"}',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                  shadows: [Shadow(color: Colors.black87, blurRadius: 6)],
                ),
              ),
              const SizedBox(width: 6),
              if (_sellerUser?.isIdVerified == true || _sellerUser?.isVerifiedSeller == true)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFF059669),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.verified, size: 11, color: Colors.white),
                      SizedBox(width: 3),
                      Text(
                        'Verified 🛡️',
                        style: TextStyle(color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),

        const SizedBox(height: 6),

        // Item Title
        Text(
          listing.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w800,
            fontSize: 16,
            shadows: [Shadow(color: Colors.black87, blurRadius: 6)],
          ),
        ),

        const SizedBox(height: 6),

        // Prominent Price Tag + Category + VIP Badge
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 6,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFFD97706), Color(0xFFF59E0B)],
                ),
                borderRadius: BorderRadius.circular(8),
                boxShadow: [
                  BoxShadow(color: Colors.black.withOpacity(0.3), blurRadius: 6),
                ],
              ),
              child: Text(
                currencyFormatter.format(listing.price),
                style: const TextStyle(
                  color: Colors.black,
                  fontSize: 15.5,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.3,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.18),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                listing.category,
                style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600),
              ),
            ),
            if (listing.isBoostedActive)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.amber.shade900,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.bolt, color: Colors.amber, size: 13),
                    SizedBox(width: 2),
                    Text(
                      'VIP REEL',
                      style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
          ],
        ),

        const SizedBox(height: 6),

        // Description preview
        Text(
          listing.description,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: Colors.white.withOpacity(0.85),
            fontSize: 12,
            height: 1.3,
            shadows: const [Shadow(color: Colors.black87, blurRadius: 4)],
          ),
        ),

        const SizedBox(height: 10),

        // One-Tap "Inspect & Buy" Button
        SizedBox(
          width: double.infinity,
          height: 38,
          child: ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppConstants.primaryColor,
              foregroundColor: Colors.white,
              elevation: 4,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            icon: const Icon(Icons.shopping_bag_outlined, size: 16),
            label: const Text(
              'Inspect Item & Buy Now',
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
            ),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ListingDetailScreen(listingId: listing.id),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
