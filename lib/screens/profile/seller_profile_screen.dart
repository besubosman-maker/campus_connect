import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../constants/app_constants.dart';
import '../../models/listing_model.dart';
import '../../models/rating_model.dart';
import '../../models/user_model.dart';
import '../../providers/auth_provider.dart';
import '../../services/auth_service.dart';
import '../../services/chat_service.dart';
import '../../services/listing_service.dart';
import '../../services/marketplace_extension_service.dart';
import '../../services/rating_service.dart';
import '../../widgets/app_image_helper.dart';
import '../../widgets/listing_card.dart';
import '../../widgets/rating_stars.dart';
import '../chat/chat_screen.dart';
import '../listing/create_listing_screen.dart';
import '../listing/listing_detail_screen.dart';
import 'edit_profile_screen.dart';

/// Public profile page for any seller (or the current user's own storefront view),
/// showing avatar, verification status, ratings, listings/reels, and customer reviews.
class SellerProfileScreen extends StatefulWidget {
  final String sellerId;
  final UserModel? initialSeller;

  const SellerProfileScreen({
    super.key,
    required this.sellerId,
    this.initialSeller,
  });

  @override
  State<SellerProfileScreen> createState() => _SellerProfileScreenState();
}

class _SellerProfileScreenState extends State<SellerProfileScreen> {
  final AuthService _authService = AuthService();
  final ListingService _listingService = ListingService();
  final RatingService _ratingService = RatingService();
  final ChatService _chatService = ChatService();

  UserModel? _seller;
  bool _isLoading = true;
  bool _isOpeningChat = false;

  @override
  void initState() {
    super.initState();
    _seller = widget.initialSeller;
    _loadSellerProfile();
  }

  Future<void> _loadSellerProfile() async {
    try {
      final fetched = await _authService.getUserProfile(widget.sellerId);
      if (mounted) {
        setState(() {
          if (fetched != null) {
            _seller = fetched;
          }
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _openChat(UserModel currentUser, UserModel seller) async {
    setState(() => _isOpeningChat = true);
    try {
      final chatId = await _chatService.startOrGetChat(
        currentUser: currentUser,
        otherUser: seller,
      );
      if (!mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ChatScreen(chatId: chatId, otherUser: seller),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not start chat: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isOpeningChat = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context);
    final currentUser = auth.userModel;
    final isOwnProfile = currentUser?.uid == widget.sellerId;
    final UserModel? effectiveSeller = isOwnProfile ? (currentUser ?? _seller) : _seller;

    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final cardBg = theme.cardTheme.color ??
        (isDark ? const Color(0xFF1E293B) : Colors.white);

    return Scaffold(
      appBar: AppBar(
        title: Text(
          isOwnProfile
              ? 'My Storefront Profile'
              : (effectiveSeller?.name ?? 'Seller Profile'),
        ),
        actions: [
          if (isOwnProfile)
            IconButton(
              icon: const Icon(Icons.edit_outlined),
              tooltip: 'Edit Profile',
              onPressed: () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const EditProfileScreen()),
                );
                _loadSellerProfile();
              },
            ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadSellerProfile,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            // 1. Seller Header Card
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: _buildProfileHeader(
                  context: context,
                  seller: effectiveSeller,
                  currentUser: currentUser,
                  isOwnProfile: isOwnProfile,
                  cardBg: cardBg,
                  isDark: isDark,
                ),
              ),
            ),

            // 2. Listings & Video Reels Section Title
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                child: Text(
                  isOwnProfile ? 'My Items & Reels' : 'Items & Video Reels',
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),

            // 3. Seller Listings Grid
            StreamBuilder<List<ListingModel>>(
              stream: _listingService.getUserListingsStream(widget.sellerId),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting &&
                    !snapshot.hasData) {
                  return const SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                  );
                }

                final allListings = snapshot.data ?? [];
                final listings = isOwnProfile
                    ? allListings
                    : allListings.where((item) => item.isAvailable).toList();

                if (listings.isEmpty) {
                  return SliverToBoxAdapter(
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: cardBg,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: isDark
                              ? Colors.white.withOpacity(0.08)
                              : Colors.grey.shade200,
                        ),
                      ),
                      child: Column(
                        children: [
                          Icon(
                            Icons.inventory_2_outlined,
                            size: 40,
                            color: Colors.grey[400],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            isOwnProfile
                                ? 'You have not posted any items yet'
                                : 'No active listings from this seller',
                            style: TextStyle(color: Colors.grey[600], fontSize: 13.5),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                return SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  sliver: SliverGrid(
                    gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                      maxCrossAxisExtent: 220,
                      mainAxisSpacing: 12,
                      crossAxisSpacing: 12,
                      childAspectRatio: 0.72,
                    ),
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final item = listings[index];
                        return ListingCard(
                          listing: item,
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => ListingDetailScreen(listingId: item.id),
                              ),
                            );
                          },
                        );
                      },
                      childCount: listings.length,
                    ),
                  ),
                );
              },
            ),

            // 4. Customer Reviews Section
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(16, 20, 16, 8),
                child: Text(
                  'Customer Reviews',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),

            StreamBuilder<List<RatingModel>>(
              stream: _ratingService.getUserRatingsStream(widget.sellerId),
              builder: (context, snapshot) {
                final ratings = snapshot.data ?? [];
                if (ratings.isEmpty) {
                  return SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                      child: Text(
                        'No customer reviews yet.',
                        style: TextStyle(color: Colors.grey[600], fontSize: 13),
                      ),
                    ),
                  );
                }

                return SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
                  sliver: SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, idx) {
                        final r = ratings[idx];
                        return Container(
                          margin: const EdgeInsets.only(bottom: 10),
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: cardBg,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: isDark
                                  ? Colors.white.withOpacity(0.08)
                                  : Colors.grey.shade200,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Row(
                                    children: List.generate(
                                      5,
                                      (starIdx) => Icon(
                                        starIdx < r.stars.round()
                                            ? Icons.star_rounded
                                            : Icons.star_outline_rounded,
                                        color: AppConstants.secondaryColor,
                                        size: 18,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    DateFormat.yMMMd().format(r.createdAt),
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: Colors.grey[500],
                                    ),
                                  ),
                                ],
                              ),
                              if (r.comment.trim().isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Text(
                                  r.comment,
                                  style: const TextStyle(fontSize: 13),
                                ),
                              ],
                            ],
                          ),
                        );
                      },
                      childCount: ratings.length,
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProfileHeader({
    required BuildContext context,
    required UserModel? seller,
    required UserModel? currentUser,
    required bool isOwnProfile,
    required Color cardBg,
    required bool isDark,
  }) {
    if (seller == null && _isLoading) {
      return Container(
        padding: const EdgeInsets.all(28),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(20),
        ),
        child: const Center(child: CircularProgressIndicator()),
      );
    }

    final displayName = seller?.name ?? 'Community Seller';
    final handle = '@${displayName.replaceAll(' ', '').toLowerCase()}';
    final hasPhoto = seller?.photoUrl != null && seller!.photoUrl!.trim().isNotEmpty;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark ? Colors.white.withOpacity(0.1) : Colors.grey.shade200,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isDark ? 0.25 : 0.05),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: AppConstants.secondaryColor, width: 2.5),
            ),
            child: CircleAvatar(
              radius: 42,
              backgroundColor: AppConstants.primaryColor,
              backgroundImage: hasPhoto
                  ? AppImageHelper.getImageProvider(seller.photoUrl!)
                  : null,
              child: !hasPhoto
                  ? Text(
                      (displayName.isNotEmpty ? displayName[0] : 'S').toUpperCase(),
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 30,
                      ),
                    )
                  : null,
            ),
          ),
          const SizedBox(height: 12),

          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: Text(
                  displayName,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
              ),
              if (seller?.isVerifiedSeller == true || seller?.isIdVerified == true) ...[
                const SizedBox(width: 6),
                const Icon(Icons.verified_rounded, color: Color(0xFF059669), size: 20),
              ],
            ],
          ),
          const SizedBox(height: 2),
          Text(
            handle,
            style: TextStyle(
              fontSize: 13,
              color: isDark ? Colors.white60 : Colors.grey[600],
            ),
          ),
          if (seller != null) ...[
            const SizedBox(height: 4),
            Text(
              'Joined ${DateFormat.yMMM().format(seller.joinedAt)}',
              style: TextStyle(fontSize: 12, color: Colors.grey[500]),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: isDark
                    ? Colors.amber.withOpacity(0.12)
                    : Colors.amber.shade50,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: isDark
                      ? Colors.amber.withOpacity(0.35)
                      : Colors.amber.shade200,
                ),
              ),
              child: RatingStars(
                rating: seller.rating,
                count: seller.ratingCount,
                starSize: 17,
              ),
            ),
          ],
          const SizedBox(height: 16),

          // Action Row: Edit/Sell for Owner, Chat/Call/Telegram for Customers
          if (isOwnProfile)
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      await Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const EditProfileScreen()),
                      );
                      _loadSellerProfile();
                    },
                    icon: const Icon(Icons.edit_outlined, size: 18),
                    label: const Text('Edit Profile'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppConstants.primaryColor,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const CreateListingScreen()),
                      );
                    },
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Post Item'),
                  ),
                ),
              ],
            )
          else if (seller != null)
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 10,
              runSpacing: 8,
              children: [
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppConstants.primaryColor,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: _isOpeningChat
                      ? null
                      : () {
                          if (currentUser == null) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Please sign in to message this seller'),
                              ),
                            );
                            return;
                          }
                          _openChat(currentUser, seller);
                        },
                  icon: const Icon(Icons.chat_bubble_outline_rounded, size: 18),
                  label: Text(_isOpeningChat ? 'Opening...' : 'Message Seller'),
                ),
                if (seller.phoneNumber != null && seller.phoneNumber!.trim().isNotEmpty)
                  OutlinedButton.icon(
                    onPressed: () => MarketplaceExtensionService()
                        .launchPhoneCall(seller.phoneNumber!),
                    icon: const Icon(Icons.phone_outlined, size: 18, color: Color(0xFF10B981)),
                    label: const Text('Call'),
                  ),
                if (seller.telegramUsername != null &&
                    seller.telegramUsername!.trim().isNotEmpty)
                  OutlinedButton.icon(
                    onPressed: () => MarketplaceExtensionService()
                        .launchTelegram(seller.telegramUsername!),
                    icon: const Icon(Icons.send_rounded, size: 18, color: Color(0xFF0284C7)),
                    label: const Text('Telegram'),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
